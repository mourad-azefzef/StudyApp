
namespace Api.Models;

public enum NotificationType
{
    StudyReminder,
    TaskReminder,
    PomodoroFinished,
    FriendInvitation,
    StudyRoomParticipant,
    LeaderboardUpdate,
    ChallengeFinished,
    AchievementUnlocked,
    DailyStreakReminder
}

public class AppNotification
{
    public Guid Id { get; set; } = Guid.NewGuid();

    public Guid UserId { get; set; }

    public NotificationType Type { get; set; }

    public string Title { get; set; } = string.Empty;

    public string Message { get; set; } = string.Empty;

    public string? Payload { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public DateTime? ReadAt { get; set; }
}
