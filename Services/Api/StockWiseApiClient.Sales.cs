using System.Net.Http;
using StockWise.Desktop.Models;

namespace StockWise.Desktop.Services;

public sealed partial class StockWiseApiClient
{

    public async Task<SaleResponse> CheckoutSaleAsync(
        int organizationId,
        string saleId,
        string paymentMethod,
        IReadOnlyList<SaleLineInput> items)
    {
        using var request = OrganizationRequest(HttpMethod.Post, "api/sales/", organizationId);
        request.Content = JsonContent(new
        {
            sale_id = saleId,
            payment_method = paymentMethod,
            items = items.Select(item => new
            {
                product_id = item.ProductId,
                quantity = item.Quantity
            })
        });
        return await SendAsync<SaleResponse>(request);
    }

    public async Task<string?> GetMerchantQrAsync(int organizationId)
    {
        using var request = OrganizationRequest(
            HttpMethod.Get, "api/sales/merchant-qr", organizationId);
        var response = await SendAsync<MerchantQrResponse>(request);
        return response.ImageData;
    }

    public async Task SaveMerchantQrAsync(int organizationId, string? imageData)
    {
        using var request = OrganizationRequest(
            HttpMethod.Put, "api/sales/merchant-qr", organizationId);
        request.Content = JsonContent(new { image_data = imageData });
        await SendWithoutResponseAsync(request);
    }
}
