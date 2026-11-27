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
public class StudyController : ControllerBase
{
    private readonly AppDbContext _db;
    public StudyController(AppDbContext db) => _db = db;

    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    // ---------- Matières ----------
    [HttpGet("api/subjects")]
    public async Task<List<SubjectResponse>> GetSubjects() =>
        await _db.Subjects.Where(s => s.UserId == Uid).OrderBy(s => s.Name)
            .Select(s => new SubjectResponse { Id = s.Id, Name = s.Name }).ToListAsync();

    [HttpPost("api/subjects")]
    public async Task<ActionResult<SubjectResponse>> AddSubject(SubjectRequest req)
    {
        var name = req.Name.Trim();
        if (await _db.Subjects.AnyAsync(s => s.UserId == Uid && s.Name == name))
            return Conflict(new { message = "Cette matière existe déjà." });
        var s = new Subject { UserId = Uid, Name = name };
        _db.Subjects.Add(s);
        await _db.SaveChangesAsync();
        return Ok(new SubjectResponse { Id = s.Id, Name = s.Name });
    }

    [HttpDelete("api/subjects/{id:guid}")]
    public async Task<IActionResult> DeleteSubject(Guid id)
    {
        var s = await _db.Subjects.FirstOrDefaultAsync(x => x.Id == id && x.UserId == Uid);
        if (s is null) return NotFound();
        _db.Subjects.Remove(s);
        await _db.SaveChangesAsync();
        return NoContent();
    }

    // ---------- Tâches ----------
    private static TaskResponse ToResponse(StudyTask t) => new()
    {
        Id = t.Id, Title = t.Title, SubjectId = t.SubjectId, DueAt = t.DueAt,
        EstimatedMinutes = t.EstimatedMinutes, Priority = t.Priority, IsDone = t.IsDone,
        IsOverdue = !t.IsDone && t.DueAt.HasValue && t.DueAt.Value < DateTime.UtcNow
    };

    [HttpGet("api/tasks")]
    public async Task<List<TaskResponse>> GetTasks([FromQuery] bool? done)
    {
        var q = _db.Tasks.Where(t => t.UserId == Uid);
        if (done.HasValue) q = q.Where(t => t.IsDone == done.Value);
        var list = await q.OrderBy(t => t.IsDone).ThenBy(t => t.DueAt).ToListAsync();
        return list.Select(ToResponse).ToList();
    }

    [HttpPost("api/tasks")]
    public async Task<ActionResult<TaskResponse>> AddTask(TaskRequest req)
    {
        var t = new StudyTask
        {
            UserId = Uid, Title = req.Title.Trim(), SubjectId = req.SubjectId,
            DueAt = req.DueAt?.ToUniversalTime(), EstimatedMinutes = req.EstimatedMinutes,
            Priority = req.Priority
        };
        _db.Tasks.Add(t);
        await _db.SaveChangesAsync();
        return Ok(ToResponse(t));
    }

    [HttpPut("api/tasks/{id:guid}")]
    public async Task<ActionResult<TaskResponse>> UpdateTask(Guid id, TaskRequest req)
    {
        var t = await _db.Tasks.FirstOrDefaultAsync(x => x.Id == id && x.UserId == Uid);
        if (t is null) return NotFound();
        t.Title = req.Title.Trim(); t.SubjectId = req.SubjectId;
        t.DueAt = req.DueAt?.ToUniversalTime(); t.EstimatedMinutes = req.EstimatedMinutes;
        t.Priority = req.Priority;
        await _db.SaveChangesAsync();
        return Ok(ToResponse(t));
    }

    [HttpPost("api/tasks/{id:guid}/complete")]
    public async Task<ActionResult<TaskResponse>> CompleteTask(Guid id)
    {
        var t = await _db.Tasks.FirstOrDefaultAsync(x => x.Id == id && x.UserId == Uid);
        if (t is null) return NotFound();
        t.IsDone = true;
        await _db.SaveChangesAsync();
        return Ok(ToResponse(t));
    }

    [HttpDelete("api/tasks/{id:guid}")]
    public async Task<IActionResult> DeleteTask(Guid id)
    {
        var t = await _db.Tasks.FirstOrDefaultAsync(x => x.Id == id && x.UserId == Uid);
        if (t is null) return NotFound();
        _db.Tasks.Remove(t);
        await _db.SaveChangesAsync();
        return NoContent();
    }
}
