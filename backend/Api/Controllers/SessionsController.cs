using System.Security.Claims;
using Api.Data;
using Api.Dtos;
using Api.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Api.Controllers;

[ApiController]
[Authorize]
[Route("api/sessions")]
public class SessionsController : ControllerBase
{
    private const int MaxSessionSeconds = 12 * 3600; // RG03 : plafond 12 h

    private readonly AppDbContext _db;
    public SessionsController(AppDbContext db) => _db = db;

    private Guid CurrentUserId =>
        Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    // Temps d'étude effectif en secondes (RG02 : calculé côté serveur)
    private static int Elapsed(StudySession s, DateTime now)
    {
        var end = s.EndedAt ?? now;
        var paused = s.TotalPausedSeconds;
        if (s.Status == SessionStatus.Paused && s.LastPausedAt.HasValue)
            end = s.LastPausedAt.Value;
        var seconds = (int)(end - s.StartedAt).TotalSeconds - paused;
        return Math.Max(0, seconds);
    }

    private static SessionResponse ToResponse(StudySession s, DateTime now) => new()
    {
        Id = s.Id,
        Mode = s.Mode,
        Status = s.Status,
        SubjectId = s.SubjectId,
        TaskId = s.TaskId,
        StartedAt = s.StartedAt,
        EndedAt = s.EndedAt,
        TargetSeconds = s.TargetSeconds,
        ElapsedSeconds = Elapsed(s, now)
    };

    private Task<StudySession?> ActiveSession() =>
        _db.StudySessions.FirstOrDefaultAsync(s =>
            s.UserId == CurrentUserId &&
            (s.Status == SessionStatus.Running || s.Status == SessionStatus.Paused));

    [HttpPost("start")]
    public async Task<ActionResult<SessionResponse>> Start(StartSessionRequest req)
    {
        var now = DateTime.UtcNow;

        // Idempotence : même ClientId = même séance, pas de double comptage
        var existing = await _db.StudySessions
            .FirstOrDefaultAsync(s => s.ClientId == req.ClientId && s.UserId == CurrentUserId);
        if (existing is not null) return Ok(ToResponse(existing, now));

        // RG03 : pas deux séances simultanées
        if (await ActiveSession() is not null)
            return Conflict(new { message = "Une séance est déjà en cours." });

        var s = new StudySession
        {
            UserId = CurrentUserId,
            SubjectId = req.SubjectId,
            TaskId = req.TaskId,
            Mode = req.Mode,
            Status = SessionStatus.Running,
            StartedAt = now,
            TargetSeconds = req.TargetSeconds,
            ClientId = req.ClientId
        };
        _db.StudySessions.Add(s);
        await _db.SaveChangesAsync();
        return Ok(ToResponse(s, now));
    }

    [HttpPost("pause")]
    public async Task<ActionResult<SessionResponse>> Pause()
    {
        var now = DateTime.UtcNow;
        var s = await ActiveSession();
        if (s is null) return NotFound(new { message = "Aucune séance en cours." });
        if (s.Status == SessionStatus.Paused) return Ok(ToResponse(s, now));

        s.Status = SessionStatus.Paused;
        s.LastPausedAt = now;
        await _db.SaveChangesAsync();
        return Ok(ToResponse(s, now));
    }

    [HttpPost("resume")]
    public async Task<ActionResult<SessionResponse>> Resume()
    {
        var now = DateTime.UtcNow;
        var s = await ActiveSession();
        if (s is null) return NotFound(new { message = "Aucune séance en cours." });
        if (s.Status == SessionStatus.Running) return Ok(ToResponse(s, now));

        if (s.LastPausedAt.HasValue)
            s.TotalPausedSeconds += (int)(now - s.LastPausedAt.Value).TotalSeconds;
        s.LastPausedAt = null;
        s.Status = SessionStatus.Running;
        await _db.SaveChangesAsync();
        return Ok(ToResponse(s, now));
    }

    [HttpPost("stop")]
    public async Task<ActionResult<SessionResponse>> Stop()
    {
        var now = DateTime.UtcNow;
        var s = await ActiveSession();
        if (s is null) return NotFound(new { message = "Aucune séance en cours." });

        // Si on arrête pendant une pause, on clôt la pause
        if (s.Status == SessionStatus.Paused && s.LastPausedAt.HasValue)
        {
            s.TotalPausedSeconds += (int)(now - s.LastPausedAt.Value).TotalSeconds;
            s.LastPausedAt = null;
        }
        s.EndedAt = now;

        var seconds = Elapsed(s, now);
        // RG01/RG03 : séance invalide si durée nulle ou irréaliste
        s.Status = (seconds <= 0 || seconds > MaxSessionSeconds)
            ? SessionStatus.Rejected
            : SessionStatus.Completed;

        await _db.SaveChangesAsync();
        return Ok(ToResponse(s, now));
    }

    [HttpGet("active")]
    public async Task<ActionResult<SessionResponse>> Active()
    {
        var s = await ActiveSession();
        if (s is null) return NotFound();
        return Ok(ToResponse(s, DateTime.UtcNow));
    }

    [HttpGet("history")]
    public async Task<ActionResult<List<SessionResponse>>> History([FromQuery] int take = 50)
    {
        take = Math.Clamp(take, 1, 200);
        var now = DateTime.UtcNow;
        var list = await _db.StudySessions
            .Where(s => s.UserId == CurrentUserId &&
                        (s.Status == SessionStatus.Completed || s.Status == SessionStatus.Rejected))
            .OrderByDescending(s => s.StartedAt)
            .Take(take)
            .ToListAsync();
        return Ok(list.Select(s => ToResponse(s, now)).ToList());
    }
}
