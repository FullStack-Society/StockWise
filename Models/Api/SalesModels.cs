using System.Text.Json.Serialization;

namespace StockWise.Desktop.Models;

public sealed record SaleLineInput(int ProductId, int Quantity);

public sealed class SaleResponse
{
    [System.Text.Json.Serialization.JsonPropertyName("sale_id")]
    public string SaleId { get; set; } = "";

    [System.Text.Json.Serialization.JsonPropertyName("items_sold")]
    public int ItemsSold { get; set; }
}

internal sealed class MerchantQrResponse
{
    [System.Text.Json.Serialization.JsonPropertyName("image_data")]
    public string? ImageData { get; set; }
}
