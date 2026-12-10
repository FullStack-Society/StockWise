using System.Text.Json.Serialization;

namespace StockWise.Desktop.Models;

public sealed class LoginResponse
{
    [JsonPropertyName("user")]
    public AccountInfo? User { get; set; }

    [JsonPropertyName("two_factor_required")]
    public bool TwoFactorRequired { get; set; }

    [JsonPropertyName("challenge_token")]
    public string? ChallengeToken { get; set; }

    [JsonPropertyName("access_token")]
    public string? AccessToken { get; set; }

    [JsonPropertyName("expires_in")]
    public int ExpiresIn { get; set; }

    [JsonPropertyName("registration_required")]
    public bool RegistrationRequired { get; set; }
}

public sealed class ApiMessageResponse
{
    [JsonPropertyName("message")]
    public string Message { get; set; } = "";
}

public sealed class RegistrationEmailCheckResponse
{
    [JsonPropertyName("exists")]
    public bool Exists { get; set; }
}

public sealed class GoogleClientConfig
{
    [JsonPropertyName("client_id")]
    public string ClientId { get; set; } = "";

    [JsonPropertyName("token_exchange_configured")]
    public bool TokenExchangeConfigured { get; set; }
}

public sealed class GoogleTokenResponse
{
    [JsonPropertyName("id_token")]
    public string IdToken { get; set; } = "";
}

public sealed class AccountInfo
{
    [JsonPropertyName("id")]
    public int Id { get; set; }

    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("email")]
    public string Email { get; set; } = "";

    [JsonPropertyName("role")]
    public string Role { get; set; } = "";
}
