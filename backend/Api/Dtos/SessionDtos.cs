using System.ComponentModel.DataAnnotations;
using Api.Models;

namespace Api.Dtos;

public class StartSessionRequest
{
    public SessionMode Mode { get; set; } = SessionMode.Focus;
    public Guid? SubjectId { get; set; }
    public Guid? TaskId { get; set; }
    [Range(60, 43200)] public int? TargetSeconds { get; set; }
    // Identifiant généré par le mobile : évite le double comptage (idempotence)
    public Guid ClientId { get; set; } = Guid.NewGuid();
}

public class SessionResponse
{
    public Guid Id { get; set; }
    public SessionMode Mode { get; set; }
    public SessionStatus Status { get; set; }
    public Guid? SubjectId { get; set; }
    public Guid? TaskId { get; set; }
    public DateTime StartedAt { get; set; }
    public DateTime? EndedAt { get; set; }
    public int? TargetSeconds { get; set; }
    public int ElapsedSeconds { get; set; }
}
