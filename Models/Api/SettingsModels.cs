using System.Text.Json.Serialization;

namespace StockWise.Desktop.Models;

public sealed class AccountSettingsInfo
{
    [JsonPropertyName("email")]
    public string Email { get; set; } = "";

    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("position")]
    public string Position { get; set; } = "";

    [JsonPropertyName("timezone")]
    public string Timezone { get; set; } = "";

    [JsonPropertyName("invitation_notifications")]
    public bool InvitationNotifications { get; set; }

    [JsonPropertyName("theme")]
    public string Theme { get; set; } = "dark";

    [JsonPropertyName("date_format")]
    public string DateFormat { get; set; } = "mdy";

    [JsonPropertyName("currency")]
    public string Currency { get; set; } = "USD";

    [JsonPropertyName("density")]
    public string Density { get; set; } = "comfortable";

    [JsonPropertyName("auto_sync_reports")]
    public bool AutoSyncReports { get; set; }

    [JsonPropertyName("prioritize_low_stock")]
    public bool PrioritizeLowStock { get; set; }

    [JsonPropertyName("avatar_data")]
    public string? AvatarData { get; set; }
}

public sealed class AccountSecurityStatusInfo
{
    [JsonPropertyName("two_factor_enabled")]
    public bool TwoFactorEnabled { get; set; }

    [JsonPropertyName("google_account_connected")]
    public bool GoogleAccountConnected { get; set; }
}

public sealed class SecurityPrivacyPreferencesInfo
{
    [JsonPropertyName("login_alert_emails")]
    public bool LoginAlertEmails { get; set; }

    [JsonPropertyName("auto_sign_out_idle")]
    public bool AutoSignOutIdle { get; set; }
}

public sealed class UsageAnalyticsConsentInfo
{
    [JsonPropertyName("enabled")]
    public bool Enabled { get; set; }
}

public sealed class TwoFactorStatusInfo
{
    [JsonPropertyName("enabled")]
    public bool Enabled { get; set; }
}

public sealed class TwoFactorEnrollmentInfo
{
    [JsonPropertyName("secret")]
    public string Secret { get; set; } = "";

    [JsonPropertyName("otpauth_uri")]
    public string OtpauthUri { get; set; } = "";
}

public sealed class TwoFactorRecoveryCodesInfo
{
    [JsonPropertyName("recovery_codes")]
    public List<string> RecoveryCodes { get; set; } = [];
}
