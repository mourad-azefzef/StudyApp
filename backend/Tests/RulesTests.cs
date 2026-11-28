using Api.Models;
using Api.Services;
using Xunit;

public class RulesTests
{
    private static DateOnly D(int day) => new(2026, 11, day);

    [Fact] // RG02 : les pauses ne sont pas comptees
    public void Seconds_ExcludesPauses()
    {
        var s = new StudySession
        {
            StartedAt = new DateTime(2026, 11, 1, 10, 0, 0, DateTimeKind.Utc),
            EndedAt = new DateTime(2026, 11, 1, 11, 0, 0, DateTimeKind.Utc),
            TotalPausedSeconds = 600
        };
        Assert.Equal(3000, ProgressService.Seconds(s));
    }

    [Fact] // RG03 : jamais de duree negative
    public void Seconds_NeverNegative()
    {
        var s = new StudySession
        {
            StartedAt = new DateTime(2026, 11, 1, 10, 0, 0, DateTimeKind.Utc),
            EndedAt = new DateTime(2026, 11, 1, 10, 1, 0, DateTimeKind.Utc),
            TotalPausedSeconds = 9999
        };
        Assert.Equal(0, ProgressService.Seconds(s));
    }

    [Fact]
    public void Seconds_OpenSession_IsZero() =>
        Assert.Equal(0, ProgressService.Seconds(new StudySession { StartedAt = DateTime.UtcNow }));

    [Fact] // RG05 : serie de jours consecutifs
    public void BestStreak_CountsConsecutiveDays()
    {
        var perDay = new Dictionary<DateOnly, int> { [D(1)] = 700, [D(2)] = 900, [D(3)] = 650, [D(5)] = 800 };
        Assert.Equal(3, ProgressService.BestStreak(perDay, 600));
    }

    [Fact]
    public void BestStreak_IgnoresDaysBelowThreshold()
    {
        var perDay = new Dictionary<DateOnly, int> { [D(1)] = 700, [D(2)] = 100, [D(3)] = 700 };
        Assert.Equal(1, ProgressService.BestStreak(perDay, 600));
    }

    [Fact]
    public void BestStreak_Empty_IsZero() =>
        Assert.Equal(0, ProgressService.BestStreak(new Dictionary<DateOnly, int>(), 600));

    [Fact] // Fuseau inconnu : repli sur UTC
    public void Tz_UnknownFallsBackToUtc() =>
        Assert.Equal(TimeZoneInfo.Utc, ProgressService.Tz("Pas/UnFuseau"));
}
