
using System.Security.Claims;
using Api.Data;
using Api.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Api.Controllers;

[ApiController]
[Authorize]
[Route("api/notifications")]
public class NotificationsController : ControllerBase
{
    private readonly AppDbContext _db;

    public NotificationsController(AppDbContext db)
    {
        _db = db;
    }

    private Guid UserId =>
        Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    // Liste des notifications de l'utilisateur connecté.
    [HttpGet]
    public async Task<IActionResult> List(
        [FromQuery] bool unreadOnly = false,
        [FromQuery] int take = 50)
    {
        take = Math.Clamp(take, 1, 100);

        var query = _db.Notifications
            .Where(n => n.UserId == UserId);

        if (unreadOnly)
            query = query.Where(n => n.ReadAt == null);

        var notifications = await query
            .OrderByDescending(n => n.CreatedAt)
            .Take(take)
            .Select(n => new
            {
                n.Id,
                n.Type,
                n.Title,
                n.Message,
                n.Payload,
                n.CreatedAt,
                n.ReadAt
            })
            .ToListAsync();

        return Ok(notifications);
    }

    // Nombre de notifications non lues.
    [HttpGet("unread-count")]
    public async Task<IActionResult> UnreadCount()
    {
        var count = await _db.Notifications
            .CountAsync(n =>
                n.UserId == UserId && n.ReadAt == null);

        return Ok(new { count });
    }

    // Marquer une notification comme lue.
    [HttpPost("{id:guid}/read")]
    public async Task<IActionResult> MarkAsRead(Guid id)
    {
        var notification = await _db.Notifications
            .FirstOrDefaultAsync(n =>
                n.Id == id && n.UserId == UserId);

        if (notification == null)
            return NotFound();

        notification.ReadAt ??= DateTime.UtcNow;

        await _db.SaveChangesAsync();

        return Ok(new { message = "Notification lue." });
    }

    // Marquer toutes les notifications comme lues.
    [HttpPost("read-all")]
    public async Task<IActionResult> MarkAllAsRead()
    {
        var notifications = await _db.Notifications
            .Where(n =>
                n.UserId == UserId && n.ReadAt == null)
            .ToListAsync();

        var now = DateTime.UtcNow;

        foreach (var notification in notifications)
            notification.ReadAt = now;

        await _db.SaveChangesAsync();

        return Ok(new { updated = notifications.Count });
    }

    // Supprimer une notification.
    [HttpDelete("{id:guid}")]
    public async Task<IActionResult> Delete(Guid id)
    {
        var notification = await _db.Notifications
            .FirstOrDefaultAsync(n =>
                n.Id == id && n.UserId == UserId);

        if (notification == null)
            return NotFound();

        _db.Notifications.Remove(notification);
        await _db.SaveChangesAsync();

        return NoContent();
    }
}
