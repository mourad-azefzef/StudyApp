
using System.Collections.Concurrent;
using System.Security.Claims;
using Api.Data;
using Api.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;

namespace Api.Hubs;

[Authorize]
public class StudyRoomHub : Hub
{
    private readonly AppDbContext _db;

    private static readonly ConcurrentDictionary<string, ConnectionInfo>
        Connections = new();

    public StudyRoomHub(AppDbContext db)
    {
        _db = db;
    }

    public async Task JoinRoom(string roomId)
    {
        if (!Guid.TryParse(roomId, out var id))
            throw new HubException("Identifiant de salon invalide.");

        var userId = GetUserId();

        var member = await _db.StudyRoomMembers
            .FirstOrDefaultAsync(m =>
                m.RoomId == id && m.UserId == userId);

        if (member == null)
            throw new HubException("Tu ne fais pas partie de ce salon.");

        await Groups.AddToGroupAsync(Context.ConnectionId, id.ToString());

        var connection = Connections.GetOrAdd(
            Context.ConnectionId,
            _ => new ConnectionInfo(userId));

        connection.Rooms.TryAdd(id, 0);

        var now = DateTime.UtcNow;

        member.Status = StudyRoomMemberStatus.Studying;
        member.LastSeenAt = now;

        if (member.StudyStartedAt == null)
            member.StudyStartedAt = now;

        await _db.SaveChangesAsync();

        await Clients.Group(id.ToString()).SendAsync(
            "MemberConnected", userId.ToString());

        await Clients.Group(id.ToString()).SendAsync(
            "MemberStatusChanged", new
            {
                userId,
                status = (int)member.Status,
                lastSeenAt = member.LastSeenAt
            });
    }

    public async Task LeaveRoom(string roomId)
    {
        if (!Guid.TryParse(roomId, out var id))
            throw new HubException("Identifiant de salon invalide.");

        await Groups.RemoveFromGroupAsync(
            Context.ConnectionId, id.ToString());

        if (Connections.TryGetValue(
            Context.ConnectionId, out var connection))
        {
            connection.Rooms.TryRemove(id, out _);
        }
    }

    public async Task UpdateStatus(string roomId, int status)
    {
        if (!Guid.TryParse(roomId, out var id))
            throw new HubException("Identifiant de salon invalide.");

        if (!Enum.IsDefined(typeof(StudyRoomMemberStatus), status) ||
            status == (int)StudyRoomMemberStatus.Offline)
        {
            throw new HubException("Statut invalide.");
        }

        var userId = GetUserId();

        if (!Connections.TryGetValue(
                Context.ConnectionId, out var connection) ||
            !connection.Rooms.ContainsKey(id))
        {
            throw new HubException("Tu n'es pas connecté à ce salon.");
        }

        var member = await _db.StudyRoomMembers
            .FirstOrDefaultAsync(m =>
                m.RoomId == id && m.UserId == userId);

        if (member == null)
            throw new HubException("Tu ne fais pas partie de ce salon.");

        var now = DateTime.UtcNow;
        var newStatus = (StudyRoomMemberStatus)status;

        if (member.Status == StudyRoomMemberStatus.Studying &&
            newStatus == StudyRoomMemberStatus.Paused)
        {
            SaveElapsedStudyTime(member, now);
        }
        else if (member.Status == StudyRoomMemberStatus.Paused &&
                 newStatus == StudyRoomMemberStatus.Studying)
        {
            member.StudyStartedAt = now;
        }

        member.Status = newStatus;
        member.LastSeenAt = now;

        await _db.SaveChangesAsync();

        await Clients.Group(id.ToString()).SendAsync(
            "MemberStatusChanged", new
            {
                userId,
                status,
                lastSeenAt = member.LastSeenAt,
                totalStudySeconds = member.TotalStudySeconds
            });
    }

    public async Task SendMessage(string roomId, string content)
    {
        if (!Guid.TryParse(roomId, out var id))
            throw new HubException("Identifiant de salon invalide.");

        content = content?.Trim() ?? "";

        if (string.IsNullOrWhiteSpace(content) ||
            content.Length > 1000)
        {
            throw new HubException("Message invalide.");
        }

        var userId = GetUserId();

        if (!Connections.TryGetValue(
                Context.ConnectionId, out var connection) ||
            !connection.Rooms.ContainsKey(id))
        {
            throw new HubException("Tu n'es pas connecté à ce salon.");
        }

        var member = await _db.StudyRoomMembers
            .FirstOrDefaultAsync(m =>
                m.RoomId == id && m.UserId == userId);

        if (member == null)
            throw new HubException("Tu ne fais pas partie de ce salon.");

        var message = new StudyRoomMessage
        {
            RoomId = id,
            UserId = userId,
            Content = content,
            CreatedAt = DateTime.UtcNow
        };

        _db.StudyRoomMessages.Add(message);
        await _db.SaveChangesAsync();

        var username = await _db.Users
            .Where(u => u.Id == userId)
            .Select(u => u.Username)
            .FirstOrDefaultAsync();

        await Clients.Group(id.ToString()).SendAsync(
            "ReceiveMessage", new
            {
                id = message.Id,
                roomId = message.RoomId,
                userId = message.UserId,
                username,
                content = message.Content,
                createdAt = message.CreatedAt
            });
    }

    public override async Task OnDisconnectedAsync(
        Exception? exception)
    {
        if (Connections.TryRemove(
            Context.ConnectionId, out var connection))
        {
            foreach (var roomId in connection.Rooms.Keys)
            {
                var anotherConnectionExists = Connections.Values.Any(c =>
                    c.UserId == connection.UserId &&
                    c.Rooms.ContainsKey(roomId));

                if (anotherConnectionExists)
                    continue;

                var member = await _db.StudyRoomMembers
                    .FirstOrDefaultAsync(m =>
                        m.RoomId == roomId &&
                        m.UserId == connection.UserId);

                if (member == null)
                    continue;

                var now = DateTime.UtcNow;

                SaveElapsedStudyTime(member, now);

                member.Status = StudyRoomMemberStatus.Offline;
                member.LastSeenAt = now;

                await _db.SaveChangesAsync();

                await Clients.Group(roomId.ToString()).SendAsync(
                    "MemberStatusChanged", new
                    {
                        userId = connection.UserId,
                        status = (int)StudyRoomMemberStatus.Offline,
                        lastSeenAt = member.LastSeenAt,
                        totalStudySeconds = member.TotalStudySeconds
                    });
            }
        }

        await base.OnDisconnectedAsync(exception);
    }

    private static void SaveElapsedStudyTime(
        StudyRoomMember member,
        DateTime now)
    {
        if (member.StudyStartedAt.HasValue)
        {
            var elapsed = (int)(
                now - member.StudyStartedAt.Value).TotalSeconds;

            if (elapsed > 0)
                member.TotalStudySeconds += elapsed;
        }

        member.StudyStartedAt = null;
    }

    private Guid GetUserId()
    {
        var value = Context.User?.FindFirstValue(
            ClaimTypes.NameIdentifier);

        if (!Guid.TryParse(value, out var userId))
            throw new HubException("Utilisateur non authentifié.");

        return userId;
    }

    private sealed class ConnectionInfo
    {
        public Guid UserId { get; }

        public ConcurrentDictionary<Guid, byte> Rooms { get; } = new();

        public ConnectionInfo(Guid userId)
        {
            UserId = userId;
        }
    }
}
