namespace Api.Models;

public enum SessionMode { Focus, Pomodoro, Stopwatch }
public enum SessionStatus { Running, Paused, Completed, Rejected }

public class StudySession
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }
    public Guid? SubjectId { get; set; }
    public Guid? TaskId { get; set; }
    public SessionMode Mode { get; set; }
    public SessionStatus Status { get; set; }
    public DateTime StartedAt { get; set; }
    public DateTime? EndedAt { get; set; }
    public int? TargetSeconds { get; set; }
    public int TotalPausedSeconds { get; set; }
    public DateTime? LastPausedAt { get; set; }
    public Guid ClientId { get; set; }
}