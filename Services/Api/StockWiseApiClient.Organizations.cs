using System.Net.Http;
using StockWise.Desktop.Models;

namespace StockWise.Desktop.Services;

public sealed partial class StockWiseApiClient
{
    public async Task<IReadOnlyList<OrganizationInfo>> GetOrganizationsAsync(string email)
    {
        var query = "?email=" + Uri.EscapeDataString(email);
        using var request = AuthenticatedRequest(HttpMethod.Get, "api/organizations/mine" + query);
        return await SendAsync<List<OrganizationInfo>>(request);
    }

    public async Task<OrganizationInfo> CreateOrganizationAsync(string email, string name)
    {
        using var request = AuthenticatedRequest(HttpMethod.Post, "api/organizations/");
        request.Content = JsonContent(new { email, organization_name = name });
        return await SendAsync<OrganizationInfo>(request);
    }
}
