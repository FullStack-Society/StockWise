using System.Net.Http;
using StockWise.Desktop.Models;

namespace StockWise.Desktop.Services;

public sealed partial class StockWiseApiClient
{

    public async Task<InventoryReportInfo> GetInventoryReportAsync(
        int organizationId,
        int days)
    {
        using var request = OrganizationRequest(
            HttpMethod.Get, $"api/reports/inventory?days={days}&offset=0", organizationId);
        return await SendAsync<InventoryReportInfo>(request);
    }

    public async Task<DashboardStockFlowInfo> GetDashboardStockFlowAsync(
        int organizationId,
        int days)
    {
        using var request = OrganizationRequest(
            HttpMethod.Get, $"api/reports/dashboard-stock-flow?days={days}", organizationId);
        return await SendAsync<DashboardStockFlowInfo>(request);
    }

    public async Task<UsageAnalyticsSummaryInfo> GetUsageAnalyticsSummaryAsync(
        int organizationId,
        int days)
    {
        using var request = OrganizationRequest(
            HttpMethod.Get, $"api/reports/usage-analytics?days={days}", organizationId);
        return await SendAsync<UsageAnalyticsSummaryInfo>(request);
    }

    public async Task RecordUsageAnalyticsPageViewAsync(
        int organizationId,
        string page)
    {
        using var request = OrganizationRequest(
            HttpMethod.Post,
            "api/reports/usage-analytics/page-view",
            organizationId);
        request.Content = JsonContent(new { page });
        await SendWithoutResponseAsync(request);
    }
}
