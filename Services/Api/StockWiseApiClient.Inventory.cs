using System.Net.Http;
using StockWise.Desktop.Models;

namespace StockWise.Desktop.Services;

public sealed partial class StockWiseApiClient
{
    public async Task<IReadOnlyList<ProductInfo>> GetInventoryAsync(int organizationId)
    {
        using var request = AuthenticatedRequest(HttpMethod.Get, "api/inventory/");
        request.Headers.Add("X-Organization-ID", organizationId.ToString());
        return await SendAsync<List<ProductInfo>>(request);
    }
}
