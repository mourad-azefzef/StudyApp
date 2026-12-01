using System.ComponentModel.DataAnnotations;
using System.Security.Claims;
using Api.Data;
using Api.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Api.Controllers;

public record ReactRequest([Required, MaxLength(20)] string Reaction);
public record CommentRequest([Required, MaxLength(500)] string Content);
public record ShareChallengeRequest([MaxLength(300)] string? Message);

[ApiController]
[Authorize]
[Route("api/activity")]
public class ActivityController : ControllerBase
{
    private readonly AppDbContext _db;
    public ActivityController(AppDbContext db) => _db = db;

    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    private Task<bool> AreFriends(Guid a, Guid b) =>
        _db.Friendships.AnyAsync(f => f.Status == FriendStatus.Accepted &&
            ((f.RequesterId == a && f.AddresseeId == b) ||
             (f.RequesterId == b && f.AddresseeId == a)));

    private async Task<bool> CanSee(Guid ownerId)
    {
        if (ownerId == Uid) return true;

        var visibility = await _db.UserPrivacies
            .Where(p => p.UserId == ownerId)
            .Select(p => (Visibility?)p.ProfileVisibility)
            .FirstOrDefaultAsync() ?? Visibility.Friends;

        return visibility == Visibility.Public ||
            (visibility == Visibility.Friends && await AreFriends(Uid, ownerId));
    }

    private async Task<bool> CanSeeActivity(Guid activityId)
    {
        var ownerId = await _db.SocialActivities
            .Where(a => a.Id == activityId)
            .Select(a => (Guid?)a.UserId)
            .FirstOrDefaultAsync();

        return ownerId.HasValue && await CanSee(ownerId.Value);
    }

    [HttpGet]
    public async Task<IActionResult> Feed([FromQuery] int take = 50)
    {
        take = Math.Clamp(take, 1, 100);

        var friendIds = await _db.Friendships
            .Where(f => f.Status == FriendStatus.Accepted &&
                (f.RequesterId == Uid || f.AddresseeId == Uid))
            .Select(f => f.RequesterId == Uid ? f.AddresseeId : f.RequesterId)
            .ToListAsync();

        var allowedIds = await _db.Users
            .Where(u => u.Id == Uid || friendIds.Contains(u.Id) ||
                _db.UserPrivacies.Any(p => p.UserId == u.Id &&
                    p.ProfileVisibility == Visibility.Public))
            .Where(u => u.Id == Uid ||
                !_db.UserPrivacies.Any(p => p.UserId == u.Id &&
                    p.ProfileVisibility == Visibility.Private))
            .Select(u => u.Id)
            .ToListAsync();

        var activities = await _db.SocialActivities
            .Where(a => allowedIds.Contains(a.UserId))
            .OrderByDescending(a => a.CreatedAt)
            .Take(take)
            .ToListAsync();

        var result = new List<object>();

        foreach (var a in activities)
        {
            var user = await _db.Users
                .Where(u => u.Id == a.UserId)
                .Select(u => new { u.Username, u.FirstName, u.LastName, u.PhotoUrl })
                .FirstAsync();

            var reactions = await _db.ActivityReactions
                .Where(r => r.ActivityId == a.Id)
                .GroupBy(r => r.Reaction)
                .Select(g => new { Reaction = g.Key, Count = g.Count() })
                .ToListAsync();

            var commentsCount = await _db.ActivityComments
                .CountAsync(c => c.ActivityId == a.Id);

            result.Add(new
            {
                a.Id, Type = (int)a.Type, a.Message, a.CreatedAt,
                User = user,
                a.StudySessionId, a.ChallengeId,
                Reactions = reactions,
                CommentsCount = commentsCount,
                MyReaction = await _db.ActivityReactions
                    .Where(r => r.ActivityId == a.Id && r.UserId == Uid)
                    .Select(r => r.Reaction).FirstOrDefaultAsync()
            });
        }

        return Ok(result);
    }

    [HttpPost("{id:guid}/react")]
    public async Task<IActionResult> React(Guid id, ReactRequest req)
    {
        if (!await CanSeeActivity(id)) return NotFound();

        var reaction = (req.Reaction ?? "").Trim().ToLowerInvariant();
        if (reaction is not ("like" or "love" or "clap" or "fire"))
            return BadRequest(new { message = "Réaction invalide." });

        var existing = await _db.ActivityReactions
            .FirstOrDefaultAsync(r => r.ActivityId == id && r.UserId == Uid);

        if (existing != null)
        {
            if (existing.Reaction == reaction)
                _db.ActivityReactions.Remove(existing);
            else
                existing.Reaction = reaction;
        }
        else
        {
            _db.ActivityReactions.Add(new ActivityReaction
            {
                ActivityId = id, UserId = Uid, Reaction = reaction
            });
        }

        await _db.SaveChangesAsync();
        return Ok();
    }

    [HttpGet("{id:guid}/comments")]
    public async Task<IActionResult> Comments(Guid id)
    {
        if (!await CanSeeActivity(id)) return NotFound();

        var comments = await (
            from c in _db.ActivityComments
            join u in _db.Users on c.UserId equals u.Id
            where c.ActivityId == id
            orderby c.CreatedAt
            select new
            {
                c.Id, c.Content, c.CreatedAt,
                User = new { u.Username, u.FirstName, u.LastName, u.PhotoUrl }
            }).ToListAsync();

        return Ok(comments);
    }

    [HttpPost("{id:guid}/comments")]
    public async Task<IActionResult> AddComment(Guid id, CommentRequest req)
    {
        if (!await CanSeeActivity(id)) return NotFound();

        var content = (req.Content ?? "").Trim();
        if (content.Length == 0 || content.Length > 500)
            return BadRequest(new { message = "Commentaire invalide (500 caractères maximum)." });

        var comment = new ActivityComment
        {
            ActivityId = id, UserId = Uid, Content = content
        };

        _db.ActivityComments.Add(comment);
        await _db.SaveChangesAsync();

        return Ok(new { comment.Id, comment.Content, comment.CreatedAt });
    }

    [HttpPost("challenge/{id:guid}/share")]
    public async Task<IActionResult> ShareChallenge(Guid id, ShareChallengeRequest req)
    {
        var challenge = await _db.Challenges.FindAsync(id);
        if (challenge is null) return NotFound();

        var joined = await _db.ChallengeParticipants
            .AnyAsync(p => p.ChallengeId == id && p.UserId == Uid);

        if (!joined) return StatusCode(403,
            new { message = "Tu dois participer au défi pour le partager." });

        var message = req.Message?.Trim();
        if (message?.Length > 300)
            return BadRequest(new { message = "Message trop long." });

        var activity = new SocialActivity
        {
            UserId = Uid,
            Type = SocialActivityType.ChallengeShared,
            ChallengeId = id,
            Message = message
        };

        _db.SocialActivities.Add(activity);
        await _db.SaveChangesAsync();

        return Ok(new { activity.Id, activity.CreatedAt });
    }
}
