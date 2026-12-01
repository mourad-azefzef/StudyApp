
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;

namespace Api.Hubs;

[Authorize]
public class NotificationsHub : Hub
{
    public override async Task OnConnectedAsync()
    {
        var userId = Context.UserIdentifier;

        if (string.IsNullOrWhiteSpace(userId))
            throw new HubException("Utilisateur non identifié.");

        await Groups.AddToGroupAsync(
            Context.ConnectionId,
            $"user:{userId}");

        await base.OnConnectedAsync();
    }
}
