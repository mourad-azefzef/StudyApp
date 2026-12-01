
using System.Security.Claims;
using System.Security.Cryptography;
using Api.Data;
using Api.Models;
using Api.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Api.Controllers;

[ApiController]
[Route("api/studyrooms")]
[Authorize]
public class StudyRoomsController : ControllerBase
{
    private readonly AppDbContext _db;
    private readonly NotificationService _notifications;

    public StudyRoomsController(
        AppDbContext db,
        NotificationService notifications)
    {
        _db = db;
        _notifications = notifications;
    }

    private Guid CurrentUserId =>
        Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    private static string GenerateCode() =>
        Convert.ToHexString(RandomNumberGenerator.GetBytes(4));

    private static void SaveElapsedStudyTime(
        StudyRoomMember member, DateTime now)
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

    [HttpGet]
    public async Task<IActionResult> GetPublicRooms()
    {
        var rooms = await _db.StudyRooms
            .Where(r => !r.IsPrivate)
            .OrderByDescending(r => r.CreatedAt)
            .Select(r => new
            {
                r.Id,
                r.Name,
                r.Description,
                r.Code,
                r.OwnerId,
                r.CreatedAt,
                MemberCount = r.Members.Count
            })
            .ToListAsync();

        return Ok(rooms);
    }

    [HttpPost]
    public async Task<IActionResult> CreateRoom(
        CreateStudyRoomRequest request)
    {
        if (string.IsNullOrWhiteSpace(request.Name) ||
            request.Name.Trim().Length > 100)
            return BadRequest("Nom du salon invalide.");

        if (request.Description?.Length > 300)
            return BadRequest("Description trop longue.");

        string code;

        do
        {
            code = GenerateCode();
        }
        while (await _db.StudyRooms.AnyAsync(r => r.Code == code));

        var now = DateTime.UtcNow;

        var room = new StudyRoom
        {
            Name = request.Name.Trim(),
            Description = request.Description?.Trim(),
            IsPrivate = request.IsPrivate,
            Code = code,
            OwnerId = CurrentUserId
        };

        _db.StudyRooms.Add(room);

        _db.StudyRoomMembers.Add(new StudyRoomMember
        {
            RoomId = room.Id,
            UserId = CurrentUserId,
            Status = StudyRoomMemberStatus.Studying,
            JoinedAt = now,
            LastSeenAt = now,
            StudyStartedAt = now
        });

        await _db.SaveChangesAsync();

        return CreatedAtAction(
            nameof(GetRoom),
            new { id = room.Id },
            new
            {
                room.Id,
                room.Name,
                room.Description,
                room.IsPrivate,
                room.Code,
                room.OwnerId
            });
    }

    [HttpPost("join")]
    public async Task<IActionResult> JoinRoom(
        JoinStudyRoomRequest request)
    {
        StudyRoom? room = null;

        if (request.RoomId.HasValue)
        {
            room = await _db.StudyRooms
                .FirstOrDefaultAsync(r =>
                    r.Id == request.RoomId.Value && !r.IsPrivate);
        }
        else if (!string.IsNullOrWhiteSpace(request.Code))
        {
            room = await _db.StudyRooms
                .FirstOrDefaultAsync(r =>
                    r.Code == request.Code.Trim().ToUpper());
        }

        if (room == null)
            return NotFound("Salon introuvable ou privé.");

        var currentUserId = CurrentUserId;

        var member = await _db.StudyRoomMembers
            .FirstOrDefaultAsync(m =>
                m.RoomId == room.Id && m.UserId == currentUserId);

        if (member == null)
        {
            var now = DateTime.UtcNow;

            _db.StudyRoomMembers.Add(new StudyRoomMember
            {
                RoomId = room.Id,
                UserId = currentUserId,
                Status = StudyRoomMemberStatus.Studying,
                JoinedAt = now,
                LastSeenAt = now,
                StudyStartedAt = now
            });

            await _db.SaveChangesAsync();

            if (room.OwnerId != currentUserId)
            {
                var username = await _db.Users
                    .Where(u => u.Id == currentUserId)
                    .Select(u => u.Username)
                    .FirstOrDefaultAsync() ?? "Un utilisateur";

                await _notifications.SendAsync(
                    room.OwnerId,
                    NotificationType.StudyRoomParticipant,
                    "Nouveau participant",
                    $"{username} a rejoint le salon « {room.Name} ».",
                    room.Id.ToString());
            }
        }

        return Ok(new { room.Id, room.Name, room.Code });
    }

    [HttpGet("{id:guid}")]
    public async Task<IActionResult> GetRoom(Guid id)
    {
        var isMember = await _db.StudyRoomMembers
            .AnyAsync(m =>
                m.RoomId == id && m.UserId == CurrentUserId);

        if (!isMember)
            return Forbid();

        var room = await _db.StudyRooms
            .Where(r => r.Id == id)
            .Select(r => new
            {
                r.Id,
                r.Name,
                r.Description,
                r.IsPrivate,
                r.Code,
                r.OwnerId
            })
            .FirstOrDefaultAsync();

        if (room == null)
            return NotFound();

        var members = await (
            from m in _db.StudyRoomMembers
            join u in _db.Users on m.UserId equals u.Id
            where m.RoomId == id
            select new
            {
                m.UserId,
                m.Status,
                m.TotalStudySeconds,
                m.StudyStartedAt,
                m.JoinedAt,
                u.Username
            }
        ).ToListAsync();

        var now = DateTime.UtcNow;

        var result = new
        {
            room.Id,
            room.Name,
            room.Description,
            room.IsPrivate,
            room.Code,
            room.OwnerId,
            Members = members.Select(m => new
            {
                m.UserId,
                m.Status,
                TotalStudySeconds = m.TotalStudySeconds +
                    (m.StudyStartedAt.HasValue
                        ? Math.Max(0, (int)(
                            now - m.StudyStartedAt.Value).TotalSeconds)
                        : 0),
                m.JoinedAt,
                m.Username
            })
        };

        return Ok(result);
    }

    [HttpGet("{id:guid}/messages")]
    public async Task<IActionResult> GetMessages(Guid id)
    {
        var isMember = await _db.StudyRoomMembers
            .AnyAsync(m =>
                m.RoomId == id && m.UserId == CurrentUserId);

        if (!isMember)
            return Forbid();

        var messages = await _db.StudyRoomMessages
            .Where(m => m.RoomId == id)
            .OrderByDescending(m => m.CreatedAt)
            .Take(100)
            .OrderBy(m => m.CreatedAt)
            .Select(m => new
            {
                m.Id,
                m.UserId,
                Username = _db.Users
                    .Where(u => u.Id == m.UserId)
                    .Select(u => u.Username)
                    .FirstOrDefault(),
                m.Content,
                m.CreatedAt
            })
            .ToListAsync();

        return Ok(messages);
    }

    [HttpPut("{id:guid}/status")]
    public async Task<IActionResult> UpdateStatus(
        Guid id, UpdateStudyRoomStatusRequest request)
    {
        if (!Enum.IsDefined(
            typeof(StudyRoomMemberStatus), request.Status))
            return BadRequest("Statut invalide.");

        var member = await _db.StudyRoomMembers
            .FirstOrDefaultAsync(m =>
                m.RoomId == id && m.UserId == CurrentUserId);

        if (member == null)
            return Forbid();

        var now = DateTime.UtcNow;

        if (member.Status == StudyRoomMemberStatus.Studying &&
            request.Status != StudyRoomMemberStatus.Studying)
        {
            SaveElapsedStudyTime(member, now);
        }
        else if (member.Status != StudyRoomMemberStatus.Studying &&
                 request.Status == StudyRoomMemberStatus.Studying)
        {
            member.StudyStartedAt = now;
        }

        member.Status = request.Status;
        member.LastSeenAt = now;

        await _db.SaveChangesAsync();

        return NoContent();
    }

    [HttpPost("{id:guid}/leave")]
    public async Task<IActionResult> LeaveRoom(Guid id)
    {
        var member = await _db.StudyRoomMembers
            .FirstOrDefaultAsync(m =>
                m.RoomId == id && m.UserId == CurrentUserId);

        if (member == null)
            return NotFound("Tu ne fais pas partie de ce salon.");

        SaveElapsedStudyTime(member, DateTime.UtcNow);

        _db.StudyRoomMembers.Remove(member);

        await _db.SaveChangesAsync();

        return NoContent();
    }
}

public class CreateStudyRoomRequest
{
    public string Name { get; set; } = "";
    public string? Description { get; set; }
    public bool IsPrivate { get; set; } = true;
}

public class JoinStudyRoomRequest
{
    public Guid? RoomId { get; set; }
    public string? Code { get; set; }
}

public class UpdateStudyRoomStatusRequest
{
    public StudyRoomMemberStatus Status { get; set; }
}
