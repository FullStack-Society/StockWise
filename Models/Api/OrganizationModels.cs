using System.Text.Json.Serialization;

namespace StockWise.Desktop.Models;

public sealed class OrganizationInfo
{
    [JsonPropertyName("organization_id")]
    public int OrganizationId { get; set; }

    [JsonPropertyName("organization_name")]
    public string OrganizationName { get; set; } = "";

    [JsonPropertyName("role")]
    public string Role { get; set; } = "";

    public override string ToString() => OrganizationName;
}

public sealed class OrganizationMemberInfo
{
    [JsonPropertyName("email")]
    public string Email { get; set; } = "";

    [JsonPropertyName("full_name")]
    public string FullName { get; set; } = "";

    [JsonPropertyName("role")]
    public string Role { get; set; } = "";

    [JsonPropertyName("status")]
    public string Status { get; set; } = "";

    [JsonPropertyName("online_status")]
    public string? OnlineStatus { get; set; }

    [JsonPropertyName("joined_at")]
    public string? JoinedAt { get; set; }
}

public sealed class OrganizationInvitationInfo
{
    [JsonPropertyName("invitation_id")]
    public int InvitationId { get; set; }

    [JsonPropertyName("organization_id")]
    public int OrganizationId { get; set; }

    [JsonPropertyName("organization_name")]
    public string OrganizationName { get; set; } = "";

    [JsonPropertyName("role")]
    public string Role { get; set; } = "";

    [JsonPropertyName("invited_by_email")]
    public string InvitedByEmail { get; set; } = "";

    [JsonPropertyName("created_at")]
    public string CreatedAt { get; set; } = "";
}

public sealed class OrganizationInvitationResponse
{
    [JsonPropertyName("organization_id")]
    public int? OrganizationId { get; set; }

    [JsonPropertyName("organization_name")]
    public string? OrganizationName { get; set; }

    [JsonPropertyName("role")]
    public string? Role { get; set; }
}

public sealed class OrganizationLeaveNotificationInfo
{
    [JsonPropertyName("notification_id")]
    public int NotificationId { get; set; }

    [JsonPropertyName("organization_id")]
    public int OrganizationId { get; set; }

    [JsonPropertyName("organization_name")]
    public string OrganizationName { get; set; } = "";

    [JsonPropertyName("actor_email")]
    public string ActorEmail { get; set; } = "";

    [JsonPropertyName("actor_name")]
    public string ActorName { get; set; } = "";

    [JsonPropertyName("created_at")]
    public string CreatedAt { get; set; } = "";

    [JsonPropertyName("read_at")]
    public string? ReadAt { get; set; }
}

public sealed class OrganizationLoginNotificationInfo
{
    [JsonPropertyName("notification_id")]
    public int NotificationId { get; set; }

    [JsonPropertyName("organization_id")]
    public int OrganizationId { get; set; }

    [JsonPropertyName("actor_name")]
    public string ActorName { get; set; } = "";

    [JsonPropertyName("actor_role")]
    public string ActorRole { get; set; } = "";

    [JsonPropertyName("created_at")]
    public string CreatedAt { get; set; } = "";

    [JsonPropertyName("read_at")]
    public string? ReadAt { get; set; }
}

internal sealed class InvitationResponse
{
    [System.Text.Json.Serialization.JsonPropertyName("invitation_id")]
    public int InvitationId { get; set; }
}
