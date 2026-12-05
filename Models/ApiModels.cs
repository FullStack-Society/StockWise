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

    [JsonPropertyName("registration_required")]
    public bool RegistrationRequired { get; set; }
}

public sealed class ApiMessageResponse
{
    [JsonPropertyName("message")]
    public string Message { get; set; } = "";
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

public sealed class OrganizationInfo
{
    [JsonPropertyName("organization_id")]
    public int OrganizationId { get; set; }

    [JsonPropertyName("organization_name")]
    public string OrganizationName { get; set; } = "";

    [JsonPropertyName("role")]
    public string Role { get; set; } = "";
}

public sealed class ProductInfo
{
    [JsonPropertyName("product_id")]
    public int ProductId { get; set; }

    [JsonPropertyName("product_name")]
    public string ProductName { get; set; } = "";

    [JsonPropertyName("sku")]
    public string Sku { get; set; } = "";

    [JsonPropertyName("category_name")]
    public string? CategoryName { get; set; }

    [JsonPropertyName("price")]
    public decimal Price { get; set; }

    [JsonPropertyName("quantity")]
    public int Quantity { get; set; }

    [JsonPropertyName("reorder_point")]
    public int ReorderPoint { get; set; }

    public string CategoryDisplay => CategoryName ?? "Uncategorized";

    public string StockStatus => Quantity <= 25
        ? "Critical"
        : Quantity <= 50
            ? "Low stock"
            : "In stock";
}
