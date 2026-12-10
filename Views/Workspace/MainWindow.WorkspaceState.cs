using System.Collections.ObjectModel;
using StockWise.Desktop.Models;

namespace StockWise.Desktop
{
    public partial class MainWindow
    {
        private readonly ObservableCollection<SaleCartItem> _saleCart = [];
        private IReadOnlyList<InventoryMovementInfo> _recentSales = [];
        private InventoryReportInfo? _currentReport;
        private UsageAnalyticsSummaryInfo? _usageAnalyticsSummary;
        private string? _usageAnalyticsError;
        private decimal _reportPurchaseOrderValue;
        private IReadOnlyList<CategoryInfo> _reportCategories = [];
        private bool _usageAnalyticsConsented;
    }
}
