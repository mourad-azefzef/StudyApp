using System.ComponentModel.DataAnnotations;

namespace Api.Models;

public enum SocialActivityType
{
    SessionCompleted,
    ChallengeShared
}

public class SocialActivity
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }
    public SocialActivityType Type { get; set; }
    public Guid? StudySessionId { get; set; }
    public Guid? ChallengeId { get; set; }
    [MaxLength(300)] public string? Message { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public class ActivityReaction
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid ActivityId { get; set; }
    public Guid UserId { get; set; }
    [MaxLength(20)] public string Reaction { get; set; } = "like";
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public class ActivityComment
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid ActivityId { get; set; }
    public Guid UserId { get; set; }
    [Required, MaxLength(500)] public string Content { get; set; } = "";
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
