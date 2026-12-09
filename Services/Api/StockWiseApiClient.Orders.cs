using System.Net.Http;
using StockWise.Desktop.Models;

namespace StockWise.Desktop.Services;

public sealed partial class StockWiseApiClient
{

    public async Task<IReadOnlyList<PurchaseOrderInfo>> GetPurchaseOrdersAsync(int organizationId)
    {
        using var request = OrganizationRequest(HttpMethod.Get, "api/orders/", organizationId);
        return await SendAsync<List<PurchaseOrderInfo>>(request);
    }

    public async Task<PurchaseOrderInfo> CreatePurchaseOrderAsync(
        int organizationId,
        string? notes,
        IReadOnlyList<PurchaseOrderLineInput> items)
    {
        using var request = OrganizationRequest(HttpMethod.Post, "api/orders/", organizationId);
        request.Content = PurchaseOrderContent(notes, items);
        return await SendAsync<PurchaseOrderInfo>(request);
    }

    public async Task<IReadOnlyList<PurchaseOrderHistoryInfo>> GetPurchaseOrderHistoryAsync(
        int organizationId)
    {
        using var request = OrganizationRequest(
            HttpMethod.Get, "api/orders/history?limit=500", organizationId);
        return await SendAsync<List<PurchaseOrderHistoryInfo>>(request);
    }

    public async Task<PurchaseOrderInfo> UpdatePurchaseOrderAsync(
        int organizationId,
        int orderId,
        string? notes,
        IReadOnlyList<PurchaseOrderLineInput> items)
    {
        using var request = OrganizationRequest(
            HttpMethod.Put, $"api/orders/{orderId}", organizationId);
        request.Content = PurchaseOrderContent(notes, items);
        return await SendAsync<PurchaseOrderInfo>(request);
    }

    public async Task<PurchaseOrderInfo> ReceivePurchaseOrderItemAsync(
        int organizationId,
        int orderId,
        int itemId,
        int quantity)
    {
        using var request = OrganizationRequest(
            HttpMethod.Post, $"api/orders/{orderId}/items/{itemId}/receive", organizationId);
        request.Content = JsonContent(new { quantity });
        return await SendAsync<PurchaseOrderInfo>(request);
    }

    public async Task DeletePurchaseOrderAsync(int organizationId, int orderId)
    {
        using var request = OrganizationRequest(
            HttpMethod.Delete, $"api/orders/{orderId}", organizationId);
        await SendWithoutResponseAsync(request);
    }
}
