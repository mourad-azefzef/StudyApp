using System.ComponentModel.DataAnnotations;
using Api.Models;

namespace Api.Dtos;

public class SubjectRequest
{
    [Required, MaxLength(100)] public string Name { get; set; } = "";
}

public class SubjectResponse
{
    public Guid Id { get; set; }
    public string Name { get; set; } = "";
}

public class TaskRequest
{
    [Required, MaxLength(200)] public string Title { get; set; } = "";
    public Guid? SubjectId { get; set; }
    public DateTime? DueAt { get; set; }
    [Range(1, 1440)] public int EstimatedMinutes { get; set; } = 30;
    public TaskPriority Priority { get; set; } = TaskPriority.Medium;
}

public class TaskResponse
{
    public Guid Id { get; set; }
    public string Title { get; set; } = "";
    public Guid? SubjectId { get; set; }
    public DateTime? DueAt { get; set; }
    public int EstimatedMinutes { get; set; }
    public TaskPriority Priority { get; set; }
    public bool IsDone { get; set; }
    public bool IsOverdue { get; set; }
}

public class SubjectStat
{
    public Guid? SubjectId { get; set; }
    public string Name { get; set; } = "";
    public int Seconds { get; set; }
}

public class DayStat
{
    public DateOnly Date { get; set; }
    public int Seconds { get; set; }
}

public class DashboardResponse
{
    public int TotalSeconds { get; set; }
    public int TodaySeconds { get; set; }
    public int WeekSeconds { get; set; }
    public int MonthSeconds { get; set; }
    public int SessionCount { get; set; }
    public int AverageSessionSeconds { get; set; }
    public int CurrentStreakDays { get; set; }
    public List<DayStat> Last7Days { get; set; } = new();
    public List<SubjectStat> BySubject { get; set; } = new();
}
