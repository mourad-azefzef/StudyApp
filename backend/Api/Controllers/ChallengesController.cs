using System.ComponentModel.DataAnnotations;
using System.Security.Claims;
using Api.Data;
using Api.Models;
using Api.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Api.Controllers;

public class CreateChallengeRequest
{
    [Required, MaxLength(100)] public string Title { get; set; } = "";
    public ChallengeType Type { get; set; }
    public DateTime StartAt { get; set; }
    public DateTime EndAt { get; set; }
    public DateTime? JoinDeadline { get; set; }
    [Range(0, 100000000)] public int TargetSeconds { get; set; }
    [Range(0, 365)] public int TargetDays { get; set; }
    [Range(0, 86400)] public int DailyMinSeconds { get; set; }
    public bool IsPublic { get; set; } = true;
}

public class JoinByCodeRequest
{
    [Required] public string Code { get; set; } = "";
}

[ApiController]
[Authorize]
[Route("api/challenges")]
public class ChallengesController : ControllerBase
{
    private readonly AppDbContext _db;
    public ChallengesController(AppDbContext db) => _db = db;

    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    private static DateTime Utc(DateTime d) =>
        d.Kind == DateTimeKind.Unspecified ? DateTime.SpecifyKind(d, DateTimeKind.Utc) : d.ToUniversalTime();

    private static string StatusOf(Challenge c, DateTime now) =>
        now < c.StartAt ? "upcoming" : now > c.EndAt ? "ended" : "active";

    private static string NewCode()
    {
        const string chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
        return new string(Enumerable.Range(0, 6).Select(_ => chars[Random.Shared.Next(chars.Length)]).ToArray());
    }

    private async Task<List<object>> Summaries(List<Challenge> list)
    {
        var ids = list.Select(c => c.Id).ToList();
        var parts = await _db.ChallengeParticipants.Where(p => ids.Contains(p.ChallengeId))
            .Select(p => new { p.ChallengeId, p.UserId }).ToListAsync();
        var now = DateTime.UtcNow;
        var me = Uid;
        return list.Select(c =>
        {
            var joined = parts.Any(p => p.ChallengeId == c.Id && p.UserId == me);
            return (object)new
            {
                c.Id, c.Title, Type = (int)c.Type, Status = StatusOf(c, now),
                c.StartAt, c.EndAt, c.JoinDeadline, c.TargetSeconds, c.TargetDays,
                c.DailyMinSeconds, c.IsPublic,
                Code = joined ? c.Code : null,
                Participants = parts.Count(p => p.ChallengeId == c.Id),
                Joined = joined
            };
        }).ToList();
    }

    [HttpPost]
    public async Task<IActionResult> Create(CreateChallengeRequest req)
    {
        var start = Utc(req.StartAt);
        var end = Utc(req.EndAt);
        if (end <= start)
            return BadRequest(new { message = "La date de fin doit suivre la date de début." });
        if ((req.Type == ChallengeType.TimeGoal || req.Type == ChallengeType.SpeedRace) && req.TargetSeconds <= 0)
            return BadRequest(new { message = "Définis un objectif de temps." });
        if (req.Type == ChallengeType.StreakChallenge && (req.DailyMinSeconds <= 0 || req.TargetDays <= 0))
            return BadRequest(new { message = "Définis un minimum quotidien et un nombre de jours." });

        string code;
        do { code = NewCode(); } while (await _db.Challenges.AnyAsync(c => c.Code == code));

        var c = new Challenge
        {
            CreatorId = Uid, Title = req.Title.Trim(), Type = req.Type,
            StartAt = start, EndAt = end,
            JoinDeadline = req.JoinDeadline.HasValue ? Utc(req.JoinDeadline.Value) : null,
            TargetSeconds = req.TargetSeconds, TargetDays = req.TargetDays,
            DailyMinSeconds = req.DailyMinSeconds, IsPublic = req.IsPublic, Code = code
        };
        _db.Challenges.Add(c);
        _db.ChallengeParticipants.Add(new ChallengeParticipant { ChallengeId = c.Id, UserId = Uid });
        await _db.SaveChangesAsync();
        return Ok((await Summaries(new List<Challenge> { c })).First());
    }

    [HttpGet]
    public async Task<IActionResult> List()
    {
        var now = DateTime.UtcNow;
        var mine = _db.ChallengeParticipants.Where(p => p.UserId == Uid).Select(p => p.ChallengeId);
        var list = await _db.Challenges
            .Where(c => mine.Contains(c.Id) || (c.IsPublic && c.EndAt > now))
            .OrderByDescending(c => c.StartAt).Take(100).ToListAsync();
        return Ok(await Summaries(list));
    }

    private async Task<IActionResult> JoinInternal(Challenge c)
    {
        var already = await _db.ChallengeParticipants.AnyAsync(p => p.ChallengeId == c.Id && p.UserId == Uid);
        if (!already)
        {
            // RG06 : pas de nouveau participant après la date limite d'inscription
            var deadline = c.JoinDeadline ?? c.EndAt;
            if (DateTime.UtcNow > deadline)
                return Conflict(new { message = "Les inscriptions sont closes pour ce défi." });
            _db.ChallengeParticipants.Add(new ChallengeParticipant { ChallengeId = c.Id, UserId = Uid });
            await _db.SaveChangesAsync();
        }
        return Ok((await Summaries(new List<Challenge> { c })).First());
    }

    [HttpPost("{id:guid}/join")]
    public async Task<IActionResult> Join(Guid id)
    {
        var c = await _db.Challenges.FindAsync(id);
        if (c is null) return NotFound(new { message = "Défi introuvable." });
        if (!c.IsPublic && c.CreatorId != Uid)
            return StatusCode(403, new { message = "Défi privé : utilise le code d'invitation." });
        return await JoinInternal(c);
    }

    [HttpPost("join-by-code")]
    public async Task<IActionResult> JoinByCode(JoinByCodeRequest req)
    {
        var code = req.Code.Trim().ToUpperInvariant();
        var c = await _db.Challenges.FirstOrDefaultAsync(x => x.Code == code);
        if (c is null) return NotFound(new { message = "Code inconnu." });
        return await JoinInternal(c);
    }

    private sealed record Row(Guid UserId, string Username, int Seconds, int Streak, bool Reached, DateTime? ReachedAt);

    // RG04 : classement calculé à partir des séances validées de la période
    private async Task<List<object>> BuildRanking(Challenge c)
    {
        var members = await (from p in _db.ChallengeParticipants
                             where p.ChallengeId == c.Id
                             join u in _db.Users on p.UserId equals u.Id
                             select new { u.Id, u.Username, u.TimeZoneId }).ToListAsync();
        var ids = members.Select(m => m.Id).ToList();
        var sessions = await _db.StudySessions
            .Where(s => ids.Contains(s.UserId) && s.Status == SessionStatus.Completed &&
                        s.EndedAt != null && s.StartedAt >= c.StartAt && s.StartedAt < c.EndAt)
            .ToListAsync();

        var rows = members.Select(m =>
        {
            var mine = sessions.Where(s => s.UserId == m.Id).OrderBy(s => s.EndedAt).ToList();
            var secs = mine.Sum(s => ProgressService.Seconds(s));

            DateTime? reachedAt = null;
            if (c.Type == ChallengeType.SpeedRace && c.TargetSeconds > 0)
            {
                var cum = 0;
                foreach (var s in mine)
                {
                    cum += ProgressService.Seconds(s);
                    if (cum >= c.TargetSeconds) { reachedAt = s.EndedAt; break; }
                }
            }

            var tz = ProgressService.Tz(m.TimeZoneId);
            var perDay = mine.GroupBy(s => DateOnly.FromDateTime(ProgressService.Local(s.StartedAt, tz)))
                .ToDictionary(g => g.Key, g => g.Sum(s => ProgressService.Seconds(s)));
            var streak = c.Type == ChallengeType.StreakChallenge
                ? ProgressService.BestStreak(perDay, c.DailyMinSeconds) : 0;

            var reached = c.Type switch
            {
                ChallengeType.TimeGoal => c.TargetSeconds > 0 && secs >= c.TargetSeconds,
                ChallengeType.SpeedRace => reachedAt != null,
                ChallengeType.StreakChallenge => c.TargetDays > 0 && streak >= c.TargetDays,
                _ => false
            };
            return new Row(m.Id, m.Username, secs, streak, reached, reachedAt);
        }).ToList();

        IEnumerable<Row> ordered = c.Type switch
        {
            ChallengeType.SpeedRace => rows.OrderBy(r => r.ReachedAt == null).ThenBy(r => r.ReachedAt).ThenByDescending(r => r.Seconds),
            ChallengeType.StreakChallenge => rows.OrderByDescending(r => r.Streak).ThenByDescending(r => r.Seconds),
            _ => rows.OrderByDescending(r => r.Seconds)
        };

        var me = Uid;
        var i = 0;
        return ordered.Select(r => (object)new
        {
            Rank = ++i, r.UserId, r.Username, r.Seconds, StreakDays = r.Streak,
            r.Reached, r.ReachedAt, IsMe = r.UserId == me
        }).ToList();
    }

    [HttpGet("{id:guid}/ranking")]
    public async Task<IActionResult> Ranking(Guid id)
    {
        var c = await _db.Challenges.FindAsync(id);
        if (c is null) return NotFound();
        var joined = await _db.ChallengeParticipants.AnyAsync(p => p.ChallengeId == id && p.UserId == Uid);
        if (!c.IsPublic && !joined) return StatusCode(403, new { message = "Défi privé." });

        return Ok(new
        {
            c.Id, c.Title, Type = (int)c.Type, Status = StatusOf(c, DateTime.UtcNow),
            c.StartAt, c.EndAt, c.TargetSeconds, c.TargetDays, c.DailyMinSeconds,
            Code = joined ? c.Code : null, Joined = joined,
            Entries = await BuildRanking(c)
        });
    }
}

[ApiController]
[Authorize]
[Route("api/leaderboard")]
public class LeaderboardController : ControllerBase
{
    private readonly AppDbContext _db;
    public LeaderboardController(AppDbContext db) => _db = db;
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    [HttpGet("weekly")]
    public async Task<IActionResult> Weekly()
    {
        var now = DateTime.UtcNow;
        var weekStart = now.Date.AddDays(-(((int)now.DayOfWeek + 6) % 7)); // lundi 00:00 UTC
        var sessions = await _db.StudySessions
            .Where(s => s.Status == SessionStatus.Completed && s.EndedAt != null && s.StartedAt >= weekStart)
            .ToListAsync();
        var totals = sessions.GroupBy(s => s.UserId)
            .Select(g => new { UserId = g.Key, Seconds = g.Sum(s => ProgressService.Seconds(s)) })
            .OrderByDescending(x => x.Seconds).Take(50).ToList();
        var ids = totals.Select(t => t.UserId).ToList();
        var names = await _db.Users.Where(u => ids.Contains(u.Id)).ToDictionaryAsync(u => u.Id, u => u.Username);
        var me = Uid;
        var i = 0;
        return Ok(totals.Select(t => new
        {
            Rank = ++i, t.UserId, Username = names.GetValueOrDefault(t.UserId, "?"),
            t.Seconds, IsMe = t.UserId == me
        }).ToList());
    }
}

[ApiController]
[Authorize]
[Route("api/progress")]
public class ProgressController : ControllerBase
{
    private readonly AppDbContext _db;
    private readonly ProgressService _progress;
    public ProgressController(AppDbContext db, ProgressService progress) { _db = db; _progress = progress; }
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    [HttpGet]
    public async Task<IActionResult> Get()
    {
        var fresh = await _progress.EvaluateAsync(Uid); // attribution automatique
        var sessions = await _db.StudySessions
            .Where(s => s.UserId == Uid && s.Status == SessionStatus.Completed && s.EndedAt != null)
            .ToListAsync();
        var total = sessions.Sum(s => ProgressService.Seconds(s));
        var owned = await _db.UserAchievements.Where(u => u.UserId == Uid)
            .ToDictionaryAsync(u => u.AchievementId, u => u.UnlockedAt);
        var all = await _db.Achievements.OrderBy(a => a.RewardXp).ToListAsync();

        var xp = total / 60 + all.Where(a => owned.ContainsKey(a.Id)).Sum(a => a.RewardXp);
        var level = (int)Math.Floor(Math.Sqrt(xp / 100.0)) + 1;

        return Ok(new
        {
            Xp = xp, Level = level,
            LevelStartXp = 100 * (level - 1) * (level - 1),
            NextLevelXp = 100 * level * level,
            NewlyUnlocked = fresh.Select(a => new { a.Code, a.Name, a.Icon, a.RewardXp }),
            Badges = all.Select(a => new
            {
                a.Code, a.Name, a.Description, a.Icon, a.RewardXp,
                Unlocked = owned.ContainsKey(a.Id)
            })
        });
    }
}
