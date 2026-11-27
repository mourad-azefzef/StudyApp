using System.ComponentModel.DataAnnotations;

namespace Api.Dtos;

public class ProfileResponse
{
    public Guid Id { get; set; }
    public string FirstName { get; set; } = "";
    public string LastName { get; set; } = "";
    public string Username { get; set; } = "";
    public string Email { get; set; } = "";
    public string? PhotoUrl { get; set; }
    public string? Country { get; set; }
    public string TimeZoneId { get; set; } = "UTC";
    public DateTime CreatedAt { get; set; }
}

public class UpdateProfileRequest
{
    [Required, MaxLength(100)] public string FirstName { get; set; } = "";
    [Required, MaxLength(100)] public string LastName { get; set; } = "";
    [Required, MinLength(3), MaxLength(50)] public string Username { get; set; } = "";
    public string? PhotoUrl { get; set; }
    public string? Country { get; set; }
    public string? TimeZoneId { get; set; }
}
