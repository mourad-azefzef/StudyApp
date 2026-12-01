
using Api.Data;
using Api.Models;
using Microsoft.AspNetCore.SignalR;
using Api.Hubs;

namespace Api.Services;

public class NotificationService
{
    private readonly AppDbContext _db;
    private readonly IHubContext<NotificationsHub> _hub;

    public NotificationService(
        AppDbContext db,
        IHubContext<NotificationsHub> hub)
    {
        _db = db;
        _hub = hub;
    }

    public async Task<AppNotification> SendAsync(
        Guid userId,
        NotificationType type,
        string title,
        string message,
        string? payload = null)
    {
        var notification = new AppNotification
        {
            UserId = userId,
            Type = type,
            Title = title,
            Message = message,
            Payload = payload,
            CreatedAt = DateTime.UtcNow
        };

        _db.Notifications.Add(notification);
        await _db.SaveChangesAsync();

        await _hub.Clients
            .Group($"user:{userId}")
            .SendAsync("ReceiveNotification", new
            {
                notification.Id,
                notification.Type,
                notification.Title,
                notification.Message,
                notification.Payload,
                notification.CreatedAt,
                notification.ReadAt
            });

        return notification;
    }
}
