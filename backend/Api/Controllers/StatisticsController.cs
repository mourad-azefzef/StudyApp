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
[Route("api/statistics")]
public class StatisticsController : ControllerBase
{
    // Seuil minimum quotidien pour maintenir une série (RG05) : 10 minutes
    private const int StreakMinSeconds = 10 * 60;

    private readonly AppDbContext _db;
    public StatisticsController(AppDbContext db) => _db = db;

    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    [HttpGet("dashboard")]
    public async Task<ActionResult<DashboardResponse>> Dashboard()
    {
        var user = await _db.Users.FindAsync(Uid);
        if (user is null) return NotFound();

        TimeZoneInfo tz;
        try { tz = TimeZoneInfo.FindSystemTimeZoneById(user.TimeZoneId); }
        catch { tz = TimeZoneInfo.Utc; }

        // RG04 : uniquement les séances validées (Completed)
        var sessions = await _db.StudySessions
            .Where(s => s.UserId == Uid && s.Status == SessionStatus.Completed && s.EndedAt != null)
            .ToListAsync();

        var items = sessions.Select(s => new
        {
            s.SubjectId,
            Seconds = Math.Max(0, (int)(s.EndedAt!.Value - s.StartedAt).TotalSeconds - s.TotalPausedSeconds),
            Day = DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(
                DateTime.SpecifyKind(s.StartedAt, DateTimeKind.Utc), tz))
        }).ToList();

        var today = DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, tz));
        var weekStart = today.AddDays(-(((int)today.DayOfWeek + 6) % 7)); // lundi
        var monthStart = new DateOnly(today.Year, today.Month, 1);

        var perDay = items.GroupBy(i => i.Day).ToDictionary(g => g.Key, g => g.Sum(x => x.Seconds));

        // RG05 : série de jours consécutifs avec au moins le seuil minimum
        int streak = 0;
        var d = perDay.GetValueOrDefault(today) >= StreakMinSeconds ? today : today.AddDays(-1);
        while (perDay.GetValueOrDefault(d) >= StreakMinSeconds) { streak++; d = d.AddDays(-1); }

        var names = await _db.Subjects.Where(s => s.UserId == Uid)
            .ToDictionaryAsync(s => s.Id, s => s.Name);

        var res = new DashboardResponse
        {
            TotalSeconds = items.Sum(i => i.Seconds),
            TodaySeconds = items.Where(i => i.Day == today).Sum(i => i.Seconds),
            WeekSeconds = items.Where(i => i.Day >= weekStart).Sum(i => i.Seconds),
            MonthSeconds = items.Where(i => i.Day >= monthStart).Sum(i => i.Seconds),
            SessionCount = items.Count,
            AverageSessionSeconds = items.Count == 0 ? 0 : items.Sum(i => i.Seconds) / items.Count,
            CurrentStreakDays = streak,
            Last7Days = Enumerable.Range(0, 7).Select(n => today.AddDays(-6 + n))
                .Select(day => new DayStat { Date = day, Seconds = perDay.GetValueOrDefault(day) }).ToList(),
            BySubject = items.GroupBy(i => i.SubjectId)
                .Select(g => new SubjectStat
                {
                    SubjectId = g.Key,
                    Name = g.Key.HasValue && names.TryGetValue(g.Key.Value, out var n) ? n : "Sans matière",
                    Seconds = g.Sum(x => x.Seconds)
                }).OrderByDescending(x => x.Seconds).ToList()
        };
        return Ok(res);
    }
}
