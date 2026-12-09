using System.Text.Json.Serialization;

namespace StockWise.Desktop.Models;

public sealed class ProductInfo
{
    [JsonPropertyName("product_id")]
    public int ProductId { get; set; }

    [JsonPropertyName("product_name")]
    public string ProductName { get; set; } = "";

    [JsonPropertyName("sku")]
    public string Sku { get; set; } = "";

    [JsonPropertyName("upc")]
    public string? Upc { get; set; }

    [JsonPropertyName("category_id")]
    public int? CategoryId { get; set; }

    [JsonPropertyName("category_name")]
    public string? CategoryName { get; set; }

    [JsonPropertyName("description")]
    public string? Description { get; set; }

    [JsonPropertyName("price")]
    public decimal Price { get; set; }

    [JsonPropertyName("variant")]
    public string? Variant { get; set; }

    [JsonPropertyName("quantity")]
    public int Quantity { get; set; }

    [JsonPropertyName("reorder_point")]
    public int ReorderPoint { get; set; }

    [JsonPropertyName("updated_at")]
    public string? UpdatedAt { get; set; }

    public string CategoryDisplay => CategoryName ?? "Uncategorized";

    public string StockStatus => Quantity == 0
        ? "Critical"
        : Quantity <= ReorderPoint
            ? "Low stock"
            : "In stock";
}

public sealed class CategoryInfo
{
    [JsonPropertyName("category_id")]
    public int CategoryId { get; set; }

    [JsonPropertyName("category_name")]
    public string CategoryName { get; set; } = "";

    public override string ToString() => CategoryName;
}

public sealed class InventoryMovementInfo
{
    [JsonPropertyName("movement_id")]
    public int MovementId { get; set; }

    [JsonPropertyName("product_id")]
    public int ProductId { get; set; }

    [JsonPropertyName("occurred_at")]
    public string OccurredAt { get; set; } = "";

    [JsonPropertyName("transaction_type")]
    public string TransactionType { get; set; } = "";

    [JsonPropertyName("product_name")]
    public string ProductName { get; set; } = "";

    [JsonPropertyName("sku")]
    public string Sku { get; set; } = "";

    [JsonPropertyName("quantity")]
    public int Quantity { get; set; }

    [JsonPropertyName("expected_quantity")]
    public int? ExpectedQuantity { get; set; }

    [JsonPropertyName("counted_quantity")]
    public int? CountedQuantity { get; set; }

    [JsonPropertyName("actor_email")]
    public string ActorEmail { get; set; } = "";

    [JsonPropertyName("remarks")]
    public string? Remarks { get; set; }
}

public sealed class InventoryDefaultsInfo
{
    [JsonPropertyName("default_reorder_point")]
    public int DefaultReorderPoint { get; set; }
}

internal sealed class StockQuantityResponse
{
    [System.Text.Json.Serialization.JsonPropertyName("quantity")]
    public int Quantity { get; set; }
}
