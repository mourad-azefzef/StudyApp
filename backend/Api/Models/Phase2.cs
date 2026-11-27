namespace Api.Models;

public enum ChallengeType { TimeGoal, SpeedRace, RankingBattle, StreakChallenge }

public class Challenge
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid CreatorId { get; set; }
    public string Title { get; set; } = "";
    public ChallengeType Type { get; set; }
    public DateTime StartAt { get; set; }
    public DateTime EndAt { get; set; }
    public DateTime? JoinDeadline { get; set; }
    public int TargetSeconds { get; set; }
    public int TargetDays { get; set; }
    public int DailyMinSeconds { get; set; }
    public string Code { get; set; } = "";
    public bool IsPublic { get; set; } = true;
}

public class ChallengeParticipant
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid ChallengeId { get; set; }
    public Guid UserId { get; set; }
    public DateTime JoinedAt { get; set; } = DateTime.UtcNow;
}

public enum AchievementType { SessionCount, TotalSeconds, NightSessions, StreakDays }

public class Achievement
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Code { get; set; } = "";
    public string Name { get; set; } = "";
    public string Description { get; set; } = "";
    public AchievementType Type { get; set; }
    public int Threshold { get; set; }
    public int RewardXp { get; set; }
    public string Icon { get; set; } = "🏅";
}

public class UserAchievement
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }
    public Guid AchievementId { get; set; }
    public DateTime UnlockedAt { get; set; } = DateTime.UtcNow;
}
