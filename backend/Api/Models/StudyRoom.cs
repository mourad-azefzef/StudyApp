
using System.ComponentModel.DataAnnotations;

namespace Api.Models;

public enum StudyRoomMemberStatus
{
    Studying,
    Paused,
    Offline
}

public class StudyRoom
{
    public Guid Id { get; set; } = Guid.NewGuid();

    [Required, MaxLength(100)]
    public string Name { get; set; } = "";

    [MaxLength(300)]
    public string? Description { get; set; }

    public bool IsPrivate { get; set; }

    [Required, MaxLength(8)]
    public string Code { get; set; } = "";

    public Guid OwnerId { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<StudyRoomMember> Members { get; set; }
        = new List<StudyRoomMember>();

    public ICollection<StudyRoomMessage> Messages { get; set; }
        = new List<StudyRoomMessage>();
}

public class StudyRoomMember
{
    public Guid Id { get; set; } = Guid.NewGuid();

    public Guid RoomId { get; set; }

    public Guid UserId { get; set; }

    public StudyRoomMemberStatus Status { get; set; }
        = StudyRoomMemberStatus.Studying;

    public DateTime JoinedAt { get; set; } = DateTime.UtcNow;

    // Temps total d'étude enregistré en secondes
    public int TotalStudySeconds { get; set; } = 0;

    // Début de la période d'étude actuelle
    public DateTime? StudyStartedAt { get; set; }

    public DateTime? LastSeenAt { get; set; }
}

public class StudyRoomMessage
{
    public Guid Id { get; set; } = Guid.NewGuid();

    public Guid RoomId { get; set; }

    public Guid UserId { get; set; }

    [Required, MaxLength(1000)]
    public string Content { get; set; } = "";

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
