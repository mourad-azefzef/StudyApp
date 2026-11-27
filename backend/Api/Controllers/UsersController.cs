using System.Security.Claims;
using Api.Data;
using Api.Dtos;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Api.Controllers;

[ApiController]
[Authorize]
[Route("api/users")]
public class UsersController : ControllerBase
{
    private readonly AppDbContext _db;
    public UsersController(AppDbContext db) => _db = db;

    private Guid CurrentUserId =>
        Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    [HttpGet("profile")]
    public async Task<ActionResult<ProfileResponse>> GetProfile()
    {
        var u = await _db.Users.FindAsync(CurrentUserId);
        if (u is null) return NotFound();
        return Ok(ToResponse(u));
    }

    [HttpPut("profile")]
    public async Task<ActionResult<ProfileResponse>> UpdateProfile(UpdateProfileRequest req)
    {
        var u = await _db.Users.FindAsync(CurrentUserId);
        if (u is null) return NotFound();

        var username = req.Username.Trim();
        if (await _db.Users.AnyAsync(x => x.Username == username && x.Id != u.Id))
            return Conflict(new { message = "Ce pseudonyme est déjà pris." });

        u.FirstName = req.FirstName.Trim();
        u.LastName = req.LastName.Trim();
        u.Username = username;
        u.PhotoUrl = req.PhotoUrl;
        u.Country = req.Country;
        if (!string.IsNullOrWhiteSpace(req.TimeZoneId)) u.TimeZoneId = req.TimeZoneId;

        await _db.SaveChangesAsync();
        return Ok(ToResponse(u));
    }

    private static ProfileResponse ToResponse(Api.Models.User u) => new()
    {
        Id = u.Id,
        FirstName = u.FirstName,
        LastName = u.LastName,
        Username = u.Username,
        Email = u.Email,
        PhotoUrl = u.PhotoUrl,
        Country = u.Country,
        TimeZoneId = u.TimeZoneId,
        CreatedAt = u.CreatedAt
    };
}
