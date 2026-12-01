
using System.Security.Claims;
using Api.Data;
using Api.Models;
using Api.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Api.Controllers;

public record InviteRequest(string Username);
public record PrivacyDto(Visibility ProfileVisibility, Visibility StatsVisibility);

[ApiController]
[Authorize]
[Route("api/friends")]
public class FriendsController : ControllerBase
{
    private readonly AppDbContext _db;
    private readonly NotificationService _notifications;

    public FriendsController(AppDbContext db, NotificationService notifications)
    {
        _db = db;
        _notifications = notifications;
    }

    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    private Task<bool> AreFriends(Guid a, Guid b) =>
        _db.Friendships.AnyAsync(f => f.Status == FriendStatus.Accepted &&
            ((f.RequesterId == a && f.AddresseeId == b) ||
             (f.RequesterId == b && f.AddresseeId == a)));

    [HttpGet("search")]
    public async Task<IActionResult> Search([FromQuery] string q)
    {
        if (string.IsNullOrWhiteSpace(q) || q.Trim().Length < 2)
            return Ok(Array.Empty<object>());

        var pattern = $"%{q.Trim()}%";
        var me = Uid;

        var list = await _db.Users
            .Where(u => u.Id != me &&
                        EF.Functions.ILike(u.Username, pattern))
            .Where(u => !_db.UserPrivacies.Any(p =>
                p.UserId == u.Id &&
                p.ProfileVisibility == Visibility.Private))
            .OrderBy(u => u.Username)
            .Take(20)
            .Select(u => new { u.Id, u.Username, u.FirstName, u.LastName })
            .ToListAsync();

        return Ok(list);
    }

    [HttpGet]
    public async Task<IActionResult> List()
    {
        var me = Uid;
        var fs = await _db.Friendships
            .Where(f => f.Status == FriendStatus.Accepted &&
                        (f.RequesterId == me || f.AddresseeId == me))
            .ToListAsync();

        var ids = fs.Select(f =>
            f.RequesterId == me ? f.AddresseeId : f.RequesterId).ToList();

        var users = await _db.Users.Where(u => ids.Contains(u.Id))
            .Select(u => new { u.Id, u.Username, u.FirstName, u.LastName })
            .ToListAsync();

        return Ok(users);
    }

    [HttpGet("requests")]
    public async Task<IActionResult> Requests()
    {
        var me = Uid;

        var list = await (from f in _db.Friendships
                          join u in _db.Users on f.RequesterId equals u.Id
                          where f.AddresseeId == me &&
                                f.Status == FriendStatus.Pending
                          orderby f.CreatedAt descending
                          select new
                          {
                              RequestId = f.Id,
                              u.Id,
                              u.Username,
                              u.FirstName,
                              u.LastName,
                              f.CreatedAt
                          }).ToListAsync();

        return Ok(list);
    }

    [HttpPost("invite")]
    public async Task<IActionResult> Invite(InviteRequest req)
    {
        var name = (req.Username ?? "").Trim().ToLower();

        if (name.Length == 0)
            return BadRequest(new { message = "Pseudo requis." });

        var other = await _db.Users.FirstOrDefaultAsync(
            u => u.Username.ToLower() == name);

        if (other is null)
            return NotFound(new { message = "Utilisateur introuvable." });

        var me = Uid;

        if (other.Id == me)
            return BadRequest(new
            {
                message = "Vous ne pouvez pas vous inviter vous-même."
            });

        var f = await _db.Friendships.FirstOrDefaultAsync(x =>
            (x.RequesterId == me && x.AddresseeId == other.Id) ||
            (x.RequesterId == other.Id && x.AddresseeId == me));

        if (f is null)
        {
            _db.Friendships.Add(new Friendship
            {
                RequesterId = me,
                AddresseeId = other.Id
            });
        }
        else if (f.Status == FriendStatus.Refused)
        {
            _db.Friendships.Remove(f);
            await _db.SaveChangesAsync();

            _db.Friendships.Add(new Friendship
            {
                RequesterId = me,
                AddresseeId = other.Id
            });
        }
        else
        {
            return Conflict(new
            {
                message = f.Status == FriendStatus.Accepted
                    ? "Déjà amis."
                    : "Demande déjà en attente."
            });
        }

        await _db.SaveChangesAsync();

        var senderUsername = await _db.Users
            .Where(u => u.Id == me)
            .Select(u => u.Username)
            .FirstOrDefaultAsync() ?? "Un utilisateur";

        await _notifications.SendAsync(
            other.Id,
            NotificationType.FriendInvitation,
            "Nouvelle invitation d'ami",
            $"{senderUsername} t'a envoyé une invitation d'ami.",
            me.ToString());

        return Ok(new { message = "Invitation envoyée." });
    }

    [HttpPost("{requestId:guid}/accept")]
    public Task<IActionResult> Accept(Guid requestId) =>
        Answer(requestId, FriendStatus.Accepted);

    [HttpPost("{requestId:guid}/refuse")]
    public Task<IActionResult> Refuse(Guid requestId) =>
        Answer(requestId, FriendStatus.Refused);

    private async Task<IActionResult> Answer(
        Guid requestId,
        FriendStatus status)
    {
        var f = await _db.Friendships.FirstOrDefaultAsync(x =>
            x.Id == requestId &&
            x.AddresseeId == Uid &&
            x.Status == FriendStatus.Pending);

        if (f is null)
            return NotFound();

        f.Status = status;
        await _db.SaveChangesAsync();

        return Ok();
    }

    [HttpDelete("{userId:guid}")]
    public async Task<IActionResult> Remove(Guid userId)
    {
        var me = Uid;

        var f = await _db.Friendships.FirstOrDefaultAsync(x =>
            (x.RequesterId == me && x.AddresseeId == userId) ||
            (x.RequesterId == userId && x.AddresseeId == me));

        if (f is null)
            return NotFound();

        _db.Friendships.Remove(f);
        await _db.SaveChangesAsync();

        return NoContent();
    }

    // RG07 : les statistiques respectent la confidentialité.
    [HttpGet("{userId:guid}/stats")]
    public async Task<IActionResult> Stats(Guid userId)
    {
        var me = Uid;
        var user = await _db.Users.FindAsync(userId);

        if (user is null)
            return NotFound();

        if (userId != me)
        {
            var vis = (await _db.UserPrivacies.FindAsync(userId))
                ?.StatsVisibility ?? Visibility.Friends;

            var allowed = vis == Visibility.Public ||
                (vis == Visibility.Friends &&
                 await AreFriends(me, userId));

            if (!allowed)
                return StatusCode(403, new
                {
                    message = "Statistiques privées."
                });
        }

        var rows = await _db.StudySessions
            .Where(s => s.UserId == userId &&
                        s.Status == SessionStatus.Completed &&
                        s.EndedAt != null)
            .Select(s => new
            {
                s.StartedAt,
                s.EndedAt,
                s.TotalPausedSeconds
            })
            .ToListAsync();

        var total = rows.Sum(r =>
            Math.Max(0,
                (int)((r.EndedAt!.Value - r.StartedAt).TotalSeconds)
                - r.TotalPausedSeconds));

        return Ok(new
        {
            user.Username,
            SessionCount = rows.Count,
            TotalSeconds = total
        });
    }
}

[ApiController]
[Authorize]
[Route("api/privacy")]
public class PrivacyController : ControllerBase
{
    private readonly AppDbContext _db;

    public PrivacyController(AppDbContext db) => _db = db;

    private Guid Uid =>
        Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    [HttpGet]
    public async Task<IActionResult> Get()
    {
        var p = await _db.UserPrivacies.FindAsync(Uid);

        return Ok(new PrivacyDto(
            p?.ProfileVisibility ?? Visibility.Friends,
            p?.StatsVisibility ?? Visibility.Friends));
    }

    [HttpPut]
    public async Task<IActionResult> Put(PrivacyDto dto)
    {
        if (!Enum.IsDefined(typeof(Visibility), dto.ProfileVisibility) ||
            !Enum.IsDefined(typeof(Visibility), dto.StatsVisibility))
        {
            return BadRequest(new
            {
                message = "Valeur de confidentialité invalide."
            });
        }

        var p = await _db.UserPrivacies.FindAsync(Uid);

        if (p is null)
        {
            p = new UserPrivacy { UserId = Uid };
            _db.UserPrivacies.Add(p);
        }

        p.ProfileVisibility = dto.ProfileVisibility;
        p.StatsVisibility = dto.StatsVisibility;

        await _db.SaveChangesAsync();

        return Ok(dto);
    }
}
