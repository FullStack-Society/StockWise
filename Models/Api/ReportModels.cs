using System.Text.Json.Serialization;

namespace StockWise.Desktop.Models;

public sealed class InventoryReportInfo
{
    [JsonPropertyName("days")]
    public int Days { get; set; }

    [JsonPropertyName("period_start")]
    public string PeriodStart { get; set; } = "";

    [JsonPropertyName("sales_revenue_tracking_since")]
    public string SalesRevenueTrackingSince { get; set; } = "";

    [JsonPropertyName("product_count")]
    public int ProductCount { get; set; }

    [JsonPropertyName("stock_units")]
    public int StockUnits { get; set; }

    [JsonPropertyName("inventory_value")]
    public decimal InventoryValue { get; set; }

    [JsonPropertyName("low_stock_count")]
    public int LowStockCount { get; set; }

    [JsonPropertyName("critical_count")]
    public int CriticalCount { get; set; }

    [JsonPropertyName("units_received")]
    public int UnitsReceived { get; set; }

    [JsonPropertyName("units_issued")]
    public int UnitsIssued { get; set; }

    [JsonPropertyName("sales_count")]
    public int SalesCount { get; set; }

    [JsonPropertyName("previous_sales_count")]
    public int PreviousSalesCount { get; set; }

    [JsonPropertyName("units_sold")]
    public int UnitsSold { get; set; }

    [JsonPropertyName("sales_revenue")]
    public decimal SalesRevenue { get; set; }

    [JsonPropertyName("transaction_count")]
    public int TransactionCount { get; set; }

    [JsonPropertyName("previous_units_received")]
    public int PreviousUnitsReceived { get; set; }

    [JsonPropertyName("previous_units_issued")]
    public int PreviousUnitsIssued { get; set; }

    [JsonPropertyName("previous_transaction_count")]
    public int PreviousTransactionCount { get; set; }

    [JsonPropertyName("monthly_transaction_count")]
    public int MonthlyTransactionCount { get; set; }

    [JsonPropertyName("monthly_units_received")]
    public int MonthlyUnitsReceived { get; set; }

    [JsonPropertyName("monthly_units_issued")]
    public int MonthlyUnitsIssued { get; set; }

    [JsonPropertyName("products")]
    public List<ReportProductInfo> Products { get; set; } = [];

    [JsonPropertyName("daily_movement")]
    public List<DailyMovementInfo> DailyMovement { get; set; } = [];

    [JsonPropertyName("yearly_movement")]
    public List<YearlyMovementInfo> YearlyMovement { get; set; } = [];
}

public sealed class DailyMovementInfo
{
    [JsonPropertyName("day")]
    public string Day { get; set; } = "";

    [JsonPropertyName("units_received")]
    public int UnitsReceived { get; set; }

    [JsonPropertyName("units_issued")]
    public int UnitsIssued { get; set; }

    [JsonPropertyName("received_value")]
    public decimal ReceivedValue { get; set; }
}

public sealed class YearlyMovementInfo
{
    [JsonPropertyName("year")]
    public int Year { get; set; }

    [JsonPropertyName("units_received")]
    public int UnitsReceived { get; set; }

    [JsonPropertyName("units_issued")]
    public int UnitsIssued { get; set; }

    [JsonPropertyName("received_value")]
    public decimal ReceivedValue { get; set; }
}

public sealed class UsageAnalyticsSummaryInfo
{
    [JsonPropertyName("days")]
    public int Days { get; set; }

    [JsonPropertyName("total_views")]
    public int TotalViews { get; set; }

    [JsonPropertyName("by_page")]
    public List<UsageAnalyticsPageInfo> ByPage { get; set; } = [];
}

public sealed class UsageAnalyticsPageInfo
{
    [JsonPropertyName("page")]
    public string Page { get; set; } = "";

    [JsonPropertyName("views")]
    public int Views { get; set; }
}

public sealed class ReportProductInfo
{
    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("sku")]
    public string Sku { get; set; } = "";

    [JsonPropertyName("category")]
    public string Category { get; set; } = "";

    [JsonPropertyName("quantity")]
    public int Quantity { get; set; }

    [JsonPropertyName("price")]
    public decimal Price { get; set; }

    [JsonPropertyName("units_issued")]
    public int UnitsIssued { get; set; }
}

public sealed class DashboardStockFlowInfo
{
    [JsonPropertyName("days")]
    public List<DashboardStockFlowDayInfo> Days { get; set; } = [];

    [JsonPropertyName("recent_receipts")]
    public List<DashboardReceiptInfo> RecentReceipts { get; set; } = [];

    [JsonPropertyName("recent_products")]
    public List<DashboardRecentProductInfo> RecentProducts { get; set; } = [];
}

public sealed class DashboardStockFlowDayInfo
{
    [JsonPropertyName("day")]
    public string Day { get; set; } = "";

    [JsonPropertyName("units_received")]
    public int UnitsReceived { get; set; }
}

public sealed class DashboardReceiptInfo
{
    [JsonPropertyName("product_id")]
    public int ProductId { get; set; }

    [JsonPropertyName("product_name")]
    public string ProductName { get; set; } = "";

    [JsonPropertyName("sku")]
    public string Sku { get; set; } = "";

    [JsonPropertyName("quantity")]
    public int Quantity { get; set; }

    [JsonPropertyName("received_at")]
    public string ReceivedAt { get; set; } = "";
}

public sealed class DashboardRecentProductInfo
{
    [JsonPropertyName("product_id")]
    public int ProductId { get; set; }

    [JsonPropertyName("product_name")]
    public string ProductName { get; set; } = "";

    [JsonPropertyName("sku")]
    public string Sku { get; set; } = "";

    [JsonPropertyName("quantity")]
    public int Quantity { get; set; }

    [JsonPropertyName("received_at")]
    public string ReceivedAt { get; set; } = "";
}
