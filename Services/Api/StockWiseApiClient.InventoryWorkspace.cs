using System.Net.Http;
using StockWise.Desktop.Models;

namespace StockWise.Desktop.Services;

public sealed partial class StockWiseApiClient
{

    public async Task<IReadOnlyList<CategoryInfo>> GetCategoriesAsync(int organizationId)
    {
        using var request = OrganizationRequest(
            HttpMethod.Get, "api/inventory/categories/", organizationId);
        return await SendAsync<List<CategoryInfo>>(request);
    }

    public async Task<IReadOnlyList<InventoryMovementInfo>> GetInventoryMovementsAsync(
        int organizationId)
    {
        using var request = OrganizationRequest(
            HttpMethod.Get, "api/inventory/movements?limit=200", organizationId);
        return await SendAsync<List<InventoryMovementInfo>>(request);
    }

    public async Task<CategoryInfo> CreateCategoryAsync(int organizationId, string name)
    {
        using var request = OrganizationRequest(
            HttpMethod.Post, "api/inventory/categories/", organizationId);
        request.Content = JsonContent(new { category_name = name });
        return await SendAsync<CategoryInfo>(request);
    }

    public async Task DeleteCategoryAsync(int organizationId, int categoryId)
    {
        using var request = OrganizationRequest(
            HttpMethod.Delete, $"api/inventory/categories/{categoryId}", organizationId);
        await SendWithoutResponseAsync(request);
    }

    public async Task<ProductInfo> CreateProductAsync(int organizationId, ProductInfo product)
    {
        using var request = OrganizationRequest(HttpMethod.Post, "api/inventory/", organizationId);
        request.Content = ProductContent(product);
        return await SendAsync<ProductInfo>(request);
    }

    public async Task<ProductInfo> UpdateProductAsync(int organizationId, ProductInfo product)
    {
        using var request = OrganizationRequest(
            HttpMethod.Put, $"api/inventory/{product.ProductId}", organizationId);
        request.Content = ProductContent(product);
        return await SendAsync<ProductInfo>(request);
    }

    public async Task DeleteProductAsync(int organizationId, int productId)
    {
        using var request = OrganizationRequest(
            HttpMethod.Delete, $"api/inventory/{productId}", organizationId);
        await SendWithoutResponseAsync(request);
    }

    public async Task AdjustProductStockAsync(
        int organizationId,
        int productId,
        string transactionType,
        int quantity,
        string remarks)
    {
        using var request = OrganizationRequest(
            HttpMethod.Post, $"api/inventory/{productId}/movements", organizationId);
        request.Content = JsonContent(new
        {
            transaction_type = transactionType,
            quantity,
            remarks
        });
        await SendAsync<StockQuantityResponse>(request);
    }

    public async Task RecordStocktakeAsync(
        int organizationId,
        int productId,
        int countedQuantity,
        string remarks)
    {
        using var request = OrganizationRequest(
            HttpMethod.Post, $"api/inventory/{productId}/stocktake", organizationId);
        request.Content = JsonContent(new
        {
            counted_quantity = countedQuantity,
            remarks
        });
        await SendAsync<StockQuantityResponse>(request);
    }
}
