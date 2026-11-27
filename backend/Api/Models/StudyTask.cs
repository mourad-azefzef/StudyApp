namespace Api.Models;

public enum TaskPriority { Low, Medium, High }

public class StudyTask
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }
    public Guid? SubjectId { get; set; }
    public string Title { get; set; } = "";
    public DateTime? DueAt { get; set; }
    public int EstimatedMinutes { get; set; }
    public TaskPriority Priority { get; set; } = TaskPriority.Medium;
    public bool IsDone { get; set; }
}
