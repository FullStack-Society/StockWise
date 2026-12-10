using System.Text.Json;
using System.Text.Json.Serialization;

namespace StockWise.Desktop.Models;

public sealed class PurchaseOrderInfo
{
    [JsonPropertyName("order_id")]
    public int OrderId { get; set; }

    [JsonPropertyName("order_number")]
    public int OrderNumber { get; set; }

    [JsonPropertyName("notes")]
    public string? Notes { get; set; }

    [JsonPropertyName("created_by_email")]
    public string CreatedByEmail { get; set; } = "";

    [JsonPropertyName("created_at")]
    public string CreatedAt { get; set; } = "";

    [JsonPropertyName("status")]
    public string Status { get; set; } = "";

    [JsonPropertyName("items")]
    public List<PurchaseOrderItemInfo> Items { get; set; } = [];
}

public sealed class PurchaseOrderItemInfo
{
    [JsonPropertyName("item_id")]
    public int ItemId { get; set; }

    [JsonPropertyName("product_id")]
    public int ProductId { get; set; }

    [JsonPropertyName("product_name")]
    public string ProductName { get; set; } = "";

    [JsonPropertyName("sku")]
    public string Sku { get; set; } = "";

    [JsonPropertyName("quantity_ordered")]
    public int QuantityOrdered { get; set; }

    [JsonPropertyName("unit_price")]
    public decimal UnitPrice { get; set; }

    [JsonPropertyName("quantity_received")]
    public int QuantityReceived { get; set; }

    [JsonPropertyName("quantity_remaining")]
    public int QuantityRemaining { get; set; }

    public string DisplayLabel => string.IsNullOrWhiteSpace(Sku)
        ? ProductName
        : $"{ProductName} ({Sku})";

    public override string ToString() => DisplayLabel;
}

public sealed class PurchaseOrderHistoryInfo
{
    [JsonPropertyName("event_id")]
    public int EventId { get; set; }

    [JsonPropertyName("order_id")]
    public int OrderId { get; set; }

    [JsonPropertyName("order_number")]
    public int OrderNumber { get; set; }

    [JsonPropertyName("event_type")]
    public string EventType { get; set; } = "";

    [JsonPropertyName("actor_email")]
    public string ActorEmail { get; set; } = "";

    [JsonPropertyName("created_at")]
    public string CreatedAt { get; set; } = "";

    [JsonPropertyName("details")]
    public JsonElement? Details { get; set; }
}

public sealed record PurchaseOrderLineInput(int ProductId, int Quantity, decimal UnitPrice);
