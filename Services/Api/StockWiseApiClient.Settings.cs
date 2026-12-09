using System.Net.Http;
using StockWise.Desktop.Models;

namespace StockWise.Desktop.Services;

public sealed partial class StockWiseApiClient
{

    public async Task<AccountSettingsInfo> GetAccountSettingsAsync()
    {
        using var request = AuthenticatedRequest(HttpMethod.Get, "api/settings/");
        return await SendAsync<AccountSettingsInfo>(request);
    }

    public async Task<AccountSecurityStatusInfo> GetAccountSecurityStatusAsync()
    {
        using var request = AuthenticatedRequest(HttpMethod.Get, "api/settings/security-status");
        return await SendAsync<AccountSecurityStatusInfo>(request);
    }

    public async Task<AccountSettingsInfo> UpdateAccountProfileAsync(string name, string timezone)
    {
        using var request = AuthenticatedRequest(HttpMethod.Put, "api/settings/profile");
        request.Content = JsonContent(new { name, timezone });
        return await SendAsync<AccountSettingsInfo>(request);
    }

    public async Task<AccountSettingsInfo> UpdateAccountPreferencesAsync(
        AccountSettingsInfo settings)
    {
        using var request = AuthenticatedRequest(HttpMethod.Put, "api/settings/preferences");
        request.Content = JsonContent(new
        {
            invitation_notifications = settings.InvitationNotifications,
            theme = settings.Theme,
            date_format = settings.DateFormat,
            currency = settings.Currency,
            density = settings.Density,
            auto_sync_reports = settings.AutoSyncReports,
            prioritize_low_stock = settings.PrioritizeLowStock
        });
        return await SendAsync<AccountSettingsInfo>(request);
    }

    public async Task UpdatePasswordAsync(string currentPassword, string newPassword)
    {
        using var request = AuthenticatedRequest(HttpMethod.Put, "api/settings/password");
        request.Content = JsonContent(new
        {
            current_password = currentPassword,
            new_password = newPassword
        });
        await SendWithoutResponseAsync(request);
    }

    public async Task<InventoryDefaultsInfo> GetInventoryDefaultsAsync()
    {
        using var request = AuthenticatedRequest(HttpMethod.Get, "api/settings/inventory-defaults");
        return await SendAsync<InventoryDefaultsInfo>(request);
    }

    public async Task<InventoryDefaultsInfo> UpdateInventoryDefaultsAsync(int reorderPoint)
    {
        using var request = AuthenticatedRequest(HttpMethod.Put, "api/settings/inventory-defaults");
        request.Content = JsonContent(new { default_reorder_point = reorderPoint });
        return await SendAsync<InventoryDefaultsInfo>(request);
    }

    public async Task<SecurityPrivacyPreferencesInfo> GetSecurityPrivacyPreferencesAsync()
    {
        using var request = AuthenticatedRequest(
            HttpMethod.Get, "api/settings/security-privacy-preferences");
        return await SendAsync<SecurityPrivacyPreferencesInfo>(request);
    }

    public async Task<SecurityPrivacyPreferencesInfo> UpdateSecurityPrivacyPreferencesAsync(
        SecurityPrivacyPreferencesInfo preferences)
    {
        using var request = AuthenticatedRequest(
            HttpMethod.Put, "api/settings/security-privacy-preferences");
        request.Content = JsonContent(new
        {
            login_alert_emails = preferences.LoginAlertEmails,
            auto_sign_out_idle = preferences.AutoSignOutIdle
        });
        return await SendAsync<SecurityPrivacyPreferencesInfo>(request);
    }

    public async Task<UsageAnalyticsConsentInfo> GetUsageAnalyticsConsentAsync()
    {
        using var request = AuthenticatedRequest(
            HttpMethod.Get, "api/settings/usage-analytics-consent");
        return await SendAsync<UsageAnalyticsConsentInfo>(request);
    }

    public async Task<UsageAnalyticsConsentInfo> UpdateUsageAnalyticsConsentAsync(bool enabled)
    {
        using var request = AuthenticatedRequest(
            HttpMethod.Put, "api/settings/usage-analytics-consent");
        request.Content = JsonContent(new { enabled });
        return await SendAsync<UsageAnalyticsConsentInfo>(request);
    }

    public async Task UpdateAccountAvatarAsync(string avatarData)
    {
        using var request = AuthenticatedRequest(HttpMethod.Put, "api/settings/avatar");
        request.Content = JsonContent(new { avatar_data = avatarData });
        await SendAsync<AccountSettingsInfo>(request);
    }

    public async Task DeleteAccountAsync()
    {
        using var request = AuthenticatedRequest(HttpMethod.Delete, "api/settings/account");
        await SendWithoutResponseAsync(request);
    }

    public async Task<TwoFactorStatusInfo> GetTwoFactorStatusAsync()
    {
        using var request = AuthenticatedRequest(HttpMethod.Get, "api/settings/mfa");
        return await SendAsync<TwoFactorStatusInfo>(request);
    }

    public async Task<TwoFactorEnrollmentInfo> BeginTwoFactorEnrollmentAsync()
    {
        using var request = AuthenticatedRequest(HttpMethod.Post, "api/settings/mfa/enroll");
        return await SendAsync<TwoFactorEnrollmentInfo>(request);
    }

    public async Task<TwoFactorRecoveryCodesInfo> ConfirmTwoFactorEnrollmentAsync(string code)
    {
        using var request = AuthenticatedRequest(HttpMethod.Post, "api/settings/mfa/confirm");
        request.Content = JsonContent(new { code });
        return await SendAsync<TwoFactorRecoveryCodesInfo>(request);
    }

    public async Task DisableTwoFactorAsync(string code)
    {
        using var request = AuthenticatedRequest(HttpMethod.Post, "api/settings/mfa/disable");
        request.Content = JsonContent(new { code });
        await SendWithoutResponseAsync(request);
    }
}
