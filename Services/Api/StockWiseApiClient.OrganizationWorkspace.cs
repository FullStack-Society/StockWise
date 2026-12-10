using System.Net.Http;
using StockWise.Desktop.Models;

namespace StockWise.Desktop.Services;

public sealed partial class StockWiseApiClient
{

    public async Task<IReadOnlyList<OrganizationMemberInfo>> GetOrganizationMembersAsync(
        int organizationId)
    {
        var email = Uri.EscapeDataString(_signedInEmail ?? "");
        using var request = OrganizationRequest(
            HttpMethod.Get,
            $"api/organizations/{organizationId}/members?actor_email={email}",
            organizationId);
        return await SendAsync<List<OrganizationMemberInfo>>(request);
    }

    public async Task InviteOrganizationMemberAsync(
        int organizationId,
        string email,
        string role)
    {
        using var request = OrganizationRequest(
            HttpMethod.Post, $"api/organizations/{organizationId}/invitations", organizationId);
        request.Content = JsonContent(new
        {
            actor_email = _signedInEmail,
            email,
            role
        });
        await SendAsync<InvitationResponse>(request);
    }

    public async Task ChangeOrganizationMemberRoleAsync(
        int organizationId,
        string email,
        string role)
    {
        using var request = OrganizationRequest(
            HttpMethod.Put,
            $"api/organizations/{organizationId}/members/{Uri.EscapeDataString(email)}/role",
            organizationId);
        request.Content = JsonContent(new
        {
            actor_email = _signedInEmail,
            role
        });
        await SendWithoutResponseAsync(request);
    }

    public async Task RemoveOrganizationMemberAsync(
        int organizationId,
        string email)
    {
        using var request = OrganizationRequest(
            HttpMethod.Delete,
            $"api/organizations/{organizationId}/members/{Uri.EscapeDataString(email)}?actor_email={Uri.EscapeDataString(_signedInEmail ?? "")}",
            organizationId);
        await SendWithoutResponseAsync(request);
    }

    public async Task RenameOrganizationAsync(int organizationId, string name)
    {
        using var request = AuthenticatedRequest(
            HttpMethod.Put, $"api/organizations/{organizationId}");
        request.Content = JsonContent(new
        {
            actor_email = _signedInEmail,
            organization_name = name
        });
        await SendAsync<OrganizationInfo>(request);
    }

    public async Task TransferOrganizationOwnershipAsync(int organizationId, string targetEmail)
    {
        using var request = AuthenticatedRequest(
            HttpMethod.Post, $"api/organizations/{organizationId}/transfer-ownership");
        request.Content = JsonContent(new
        {
            actor_email = _signedInEmail,
            target_email = targetEmail
        });
        await SendWithoutResponseAsync(request);
    }

    public async Task DeleteOrganizationAsync(int organizationId)
    {
        var actor = Uri.EscapeDataString(_signedInEmail ?? "");
        using var request = AuthenticatedRequest(
            HttpMethod.Delete, $"api/organizations/{organizationId}?actor_email={actor}");
        await SendWithoutResponseAsync(request);
    }

    public async Task LeaveOrganizationAsync(int organizationId)
    {
        var email = Uri.EscapeDataString(_signedInEmail ?? "");
        using var request = AuthenticatedRequest(
            HttpMethod.Post, $"api/organizations/{organizationId}/leave?email={email}");
        await SendWithoutResponseAsync(request);
    }

    public async Task<IReadOnlyList<OrganizationInvitationInfo>> GetPendingInvitationsAsync(string email)
    {
        using var request = AuthenticatedRequest(
            HttpMethod.Get, "api/organizations/invitations?email=" + Uri.EscapeDataString(email));
        return await SendAsync<List<OrganizationInvitationInfo>>(request);
    }

    public async Task<OrganizationInvitationResponse> RespondToOrganizationInvitationAsync(
        int invitationId,
        string email,
        bool accept)
    {
        using var request = AuthenticatedRequest(
            HttpMethod.Post, $"api/organizations/invitations/{invitationId}/respond");
        request.Content = JsonContent(new { email, accept });
        return await SendAsync<OrganizationInvitationResponse>(request);
    }

    public async Task<IReadOnlyList<OrganizationLeaveNotificationInfo>>
        GetOrganizationLeaveNotificationsAsync(string email)
    {
        using var request = AuthenticatedRequest(
            HttpMethod.Get,
            "api/organizations/notifications?email=" + Uri.EscapeDataString(email));
        return await SendAsync<List<OrganizationLeaveNotificationInfo>>(request);
    }

    public async Task MarkOrganizationLeaveNotificationReadAsync(
        int notificationId,
        string email)
    {
        using var request = AuthenticatedRequest(
            HttpMethod.Put,
            $"api/organizations/notifications/{notificationId}/read?email={Uri.EscapeDataString(email)}");
        await SendWithoutResponseAsync(request);
    }

    public async Task DeleteOrganizationLeaveNotificationAsync(
        int notificationId,
        string email)
    {
        using var request = AuthenticatedRequest(
            HttpMethod.Delete,
            $"api/organizations/notifications/{notificationId}?email={Uri.EscapeDataString(email)}");
        await SendWithoutResponseAsync(request);
    }

    public async Task<IReadOnlyList<OrganizationLoginNotificationInfo>>
        GetOrganizationLoginNotificationsAsync(int organizationId)
    {
        using var request = OrganizationRequest(
            HttpMethod.Get,
            "api/organizations/login-notifications",
            organizationId);
        return await SendAsync<List<OrganizationLoginNotificationInfo>>(request);
    }

    public async Task MarkOrganizationLoginNotificationReadAsync(
        int organizationId,
        int notificationId)
    {
        using var request = OrganizationRequest(
            HttpMethod.Put,
            $"api/organizations/login-notifications/{notificationId}/read",
            organizationId);
        await SendWithoutResponseAsync(request);
    }

    public async Task PublishOrganizationMemberLoginAsync(int organizationId)
    {
        using var request = OrganizationRequest(
            HttpMethod.Post,
            "api/organizations/member-login",
            organizationId);
        await SendWithoutResponseAsync(request);
    }

    public async Task HeartbeatOrganizationPresenceAsync(int organizationId)
    {
        using var request = OrganizationRequest(
            HttpMethod.Post,
            "api/organizations/presence/heartbeat",
            organizationId);
        await SendWithoutResponseAsync(request);
    }
}
