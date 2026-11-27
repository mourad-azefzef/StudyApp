using Api.Data;
using Api.Models;
using Microsoft.EntityFrameworkCore;

namespace Api.Services;

public class ProgressService
{
    private readonly AppDbContext _db;
    public ProgressService(AppDbContext db) => _db = db;

    // Durée utile d'une séance validée (RG02 : calcul serveur)
    public static int Seconds(StudySession s) =>
        s.EndedAt is null ? 0
            : Math.Max(0, (int)(s.EndedAt.Value - s.StartedAt).TotalSeconds - s.TotalPausedSeconds);

    public static TimeZoneInfo Tz(string? id)
    {
        try { return TimeZoneInfo.FindSystemTimeZoneById(id ?? "UTC"); }
        catch { return TimeZoneInfo.Utc; }
    }

    public static DateTime Local(DateTime utc, TimeZoneInfo tz) =>
        TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), tz);

    // RG05 : plus longue série de jours consécutifs >= seuil
    public static int BestStreak(Dictionary<DateOnly, int> perDay, int minSeconds)
    {
        int best = 0, cur = 0;
        DateOnly? prev = null;
        foreach (var d in perDay.Where(x => x.Value >= minSeconds).Select(x => x.Key).OrderBy(x => x))
        {
            cur = prev.HasValue && d.DayNumber - prev.Value.DayNumber == 1 ? cur + 1 : 1;
            best = Math.Max(best, cur);
            prev = d;
        }
        return best;
    }

    // Badges configurables : ce sont des lignes de la table Achievements
    public static async Task SeedAsync(AppDbContext db)
    {
        if (await db.Achievements.AnyAsync()) return;
        db.Achievements.AddRange(
            new Achievement { Code = "first_step", Name = "First Step", Description = "Terminer ta première séance", Type = AchievementType.SessionCount, Threshold = 1, RewardXp = 50, Icon = "👣" },
            new Achievement { Code = "focus_master", Name = "Focus Master", Description = "Cumuler 10 heures d'étude", Type = AchievementType.TotalSeconds, Threshold = 10 * 3600, RewardXp = 200, Icon = "🎯" },
            new Achievement { Code = "night_owl", Name = "Night Owl", Description = "5 séances nocturnes (22h-5h)", Type = AchievementType.NightSessions, Threshold = 5, RewardXp = 150, Icon = "🦉" },
            new Achievement { Code = "consistency", Name = "Consistency", Description = "7 jours consécutifs (10 min/jour)", Type = AchievementType.StreakDays, Threshold = 7, RewardXp = 300, Icon = "🔥" },
            new Achievement { Code = "study_champion", Name = "Study Champion", Description = "Cumuler 100 heures d'étude", Type = AchievementType.TotalSeconds, Threshold = 100 * 3600, RewardXp = 1000, Icon = "🏆" });
        await db.SaveChangesAsync();
    }

    // Attribue automatiquement les badges mérités ; renvoie les nouveaux
    public async Task<List<Achievement>> EvaluateAsync(Guid uid)
    {
        var fresh = new List<Achievement>();
        var user = await _db.Users.FindAsync(uid);
        if (user is null) return fresh;
        var tz = Tz(user.TimeZoneId);

        var sessions = await _db.StudySessions
            .Where(s => s.UserId == uid && s.Status == SessionStatus.Completed && s.EndedAt != null)
            .ToListAsync();

        var total = sessions.Sum(s => Seconds(s));
        var night = sessions.Count(s => { var h = Local(s.StartedAt, tz).Hour; return h >= 22 || h < 5; });
        var perDay = sessions
            .GroupBy(s => DateOnly.FromDateTime(Local(s.StartedAt, tz)))
            .ToDictionary(g => g.Key, g => g.Sum(s => Seconds(s)));
        var best = BestStreak(perDay, 600);

        var owned = await _db.UserAchievements.Where(u => u.UserId == uid)
            .Select(u => u.AchievementId).ToListAsync();

        foreach (var a in await _db.Achievements.ToListAsync())
        {
            if (owned.Contains(a.Id)) continue;
            var value = a.Type switch
            {
                AchievementType.SessionCount => sessions.Count,
                AchievementType.TotalSeconds => total,
                AchievementType.NightSessions => night,
                AchievementType.StreakDays => best,
                _ => 0
            };
            if (value >= a.Threshold)
            {
                _db.UserAchievements.Add(new UserAchievement { UserId = uid, AchievementId = a.Id });
                fresh.Add(a);
            }
        }
        if (fresh.Count > 0) await _db.SaveChangesAsync();
        return fresh;
    }
}
