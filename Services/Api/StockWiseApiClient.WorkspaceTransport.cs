using System.Net.Http;
using StockWise.Desktop.Models;

namespace StockWise.Desktop.Services;

public sealed partial class StockWiseApiClient
{

    private HttpRequestMessage OrganizationRequest(
        HttpMethod method,
        string path,
        int organizationId)
    {
        var request = AuthenticatedRequest(method, path);
        request.Headers.Add("X-Organization-ID", organizationId.ToString());
        return request;
    }

    private static StringContent ProductContent(ProductInfo product) =>
        JsonContent(new
        {
            product_name = product.ProductName,
            sku = product.Sku,
            upc = product.Upc,
            category_id = product.CategoryId,
            description = product.Description,
            price = product.Price,
            variant = product.Variant,
            quantity = product.Quantity,
            reorder_point = product.ReorderPoint
        });

    private static StringContent PurchaseOrderContent(
        string? notes,
        IReadOnlyList<PurchaseOrderLineInput> items) =>
        JsonContent(new
        {
            notes,
            items = items.Select(item => new
            {
                product_id = item.ProductId,
                quantity_ordered = item.Quantity,
                unit_price = item.UnitPrice
            })
        });

    private async Task SendWithoutResponseAsync(HttpRequestMessage request)
    {
        HttpResponseMessage response;
        try
        {
            response = await _httpClient.SendAsync(request);
        }
        catch (TaskCanceledException)
        {
            throw new StockWiseApiException("The server request timed out. Check the server and try again.");
        }
        catch (HttpRequestException)
        {
            throw new StockWiseApiException(
                $"Can't reach the StockWise API at {_httpClient.BaseAddress}. Make sure the API is running and STOCKWISE_API_URL matches its APP_PORT.");
        }

        using (response)
        {
            if (!response.IsSuccessStatusCode)
            {
                var responseBody = await response.Content.ReadAsStringAsync();
                throw new StockWiseApiException(
                    ApiErrorMessageParser.Read(response.StatusCode, responseBody));
            }
        }
    }

    private string? _signedInEmail;
}
