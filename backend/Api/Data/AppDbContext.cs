using Api.Models;
using Microsoft.EntityFrameworkCore;

namespace Api.Data;

public class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options) : base(options) { }

    public DbSet<User> Users => Set<User>();
    public DbSet<Subject> Subjects => Set<Subject>();
    public DbSet<StudySession> StudySessions => Set<StudySession>();
    public DbSet<StudyTask> Tasks => Set<StudyTask>();
    public DbSet<Challenge> Challenges => Set<Challenge>();
    public DbSet<ChallengeParticipant> ChallengeParticipants => Set<ChallengeParticipant>();
    public DbSet<Achievement> Achievements => Set<Achievement>();
    public DbSet<UserAchievement> UserAchievements => Set<UserAchievement>();

    protected override void OnModelCreating(ModelBuilder b)
    {
        b.Entity<User>().HasIndex(u => u.Email).IsUnique();
        b.Entity<User>().HasIndex(u => u.Username).IsUnique();
        b.Entity<StudySession>().HasIndex(s => s.ClientId).IsUnique();
        b.Entity<Challenge>().HasIndex(c => c.Code).IsUnique();
        b.Entity<ChallengeParticipant>().HasIndex(p => new { p.ChallengeId, p.UserId }).IsUnique();
        b.Entity<Achievement>().HasIndex(a => a.Code).IsUnique();
        b.Entity<UserAchievement>().HasIndex(u => new { u.UserId, u.AchievementId }).IsUnique();
    }
}
