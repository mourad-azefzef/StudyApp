namespace Api.Models;

public enum FriendStatus { Pending, Accepted, Refused }
public enum Visibility { Private, Friends, Public }

public class Friendship
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid RequesterId { get; set; }
    public Guid AddresseeId { get; set; }
    public FriendStatus Status { get; set; } = FriendStatus.Pending;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public class UserPrivacy
{
    public Guid UserId { get; set; }
    public Visibility ProfileVisibility { get; set; } = Visibility.Friends;
    public Visibility StatsVisibility { get; set; } = Visibility.Friends;
}
