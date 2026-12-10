using System.Net.Http;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using StockWise.Desktop.Models;

namespace StockWise.Desktop.Services;

public sealed partial class StockWiseApiClient : IDisposable
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNameCaseInsensitive = true,
        NumberHandling = JsonNumberHandling.AllowReadingFromString
    };

    private readonly HttpClient _httpClient;
    private string? _accessToken;

    public StockWiseApiClient(string serverUrl)
    {
        if (!Uri.TryCreate(serverUrl.TrimEnd('/') + "/", UriKind.Absolute, out var baseAddress)
            || (baseAddress.Scheme != Uri.UriSchemeHttp && baseAddress.Scheme != Uri.UriSchemeHttps))
        {
            throw new ArgumentException("Enter a valid server URL, such as http://127.0.0.1:8000.");
        }

        _httpClient = new HttpClient
        {
            BaseAddress = baseAddress,
            Timeout = TimeSpan.FromSeconds(15)
        };
    }

    public void RestoreAccessToken(string accessToken, string email)
    {
        _accessToken = accessToken;
        _signedInEmail = email;
    }

    public string? AccessToken => _accessToken;

    private HttpRequestMessage AuthenticatedRequest(HttpMethod method, string path)
    {
        if (string.IsNullOrWhiteSpace(_accessToken))
        {
            throw new InvalidOperationException("Sign in before requesting organization data.");
        }

        var request = new HttpRequestMessage(method, path);
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", _accessToken);
        return request;
    }

    private static StringContent JsonContent<T>(T value) =>
        new(JsonSerializer.Serialize(value, JsonOptions), Encoding.UTF8, "application/json");

    private void AcceptAccessToken(LoginResponse response)
    {
        if (!response.TwoFactorRequired && !string.IsNullOrWhiteSpace(response.AccessToken))
        {
            _accessToken = response.AccessToken;
            _signedInEmail = response.User?.Email;
        }
    }

    private async Task<T> SendAsync<T>(HttpRequestMessage request)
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
            var responseBody = await response.Content.ReadAsStringAsync();
            if (!response.IsSuccessStatusCode)
            {
                throw new StockWiseApiException(
                    ApiErrorMessageParser.Read(response.StatusCode, responseBody));
            }

            try
            {
                var value = JsonSerializer.Deserialize<T>(responseBody, JsonOptions);
                return value ?? throw new StockWiseApiException("The StockWise API returned an empty response.");
            }
            catch (JsonException)
            {
                throw new StockWiseApiException("The StockWise API returned data in an unexpected format.");
            }
        }
    }

    public void Dispose() => _httpClient.Dispose();
}
