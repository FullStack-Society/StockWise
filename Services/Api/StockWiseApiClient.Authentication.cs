using System.Net.Http;
using StockWise.Desktop.Models;

namespace StockWise.Desktop.Services;

public sealed partial class StockWiseApiClient
{
    public async Task<GoogleClientConfig> GetGoogleDesktopClientConfigAsync()
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, "api/auth/google/desktop-client");
        return await SendAsync<GoogleClientConfig>(request);
    }

    public async Task<string> ExchangeGoogleAuthorizationCodeAsync(
        string code,
        string redirectUri,
        string codeVerifier)
    {
        var baseAddress = _httpClient.BaseAddress;
        if (baseAddress is not null
            && baseAddress.Scheme != Uri.UriSchemeHttps
            && !baseAddress.IsLoopback)
        {
            throw new StockWiseApiException(
                "Google sign-in requires an HTTPS API address unless the API is running on this computer.");
        }

        using var request = new HttpRequestMessage(HttpMethod.Post, "api/auth/google/exchange");
        request.Content = JsonContent(new
        {
            code,
            redirect_uri = redirectUri,
            code_verifier = codeVerifier
        });
        var response = await SendAsync<GoogleTokenResponse>(request);
        return response.IdToken;
    }

    public async Task StartRegistrationAsync(string name, string email, string password)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "api/auth/register");
        request.Content = JsonContent(new { name, email, password });
        await SendAsync<ApiMessageResponse>(request);
    }

    public async Task<bool> RegistrationEmailExistsAsync(string email)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "api/auth/register/check");
        request.Content = JsonContent(new { email });
        var response = await SendAsync<RegistrationEmailCheckResponse>(request);
        return response.Exists;
    }

    public async Task CheckGoogleRegistrationAsync(string credential, string nonce)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "api/auth/google");
        request.Content = JsonContent(new
        {
            credential,
            nonce,
            device_id = Guid.NewGuid().ToString("N"),
            mode = "register"
        });
        await SendAsync<LoginResponse>(request);
    }

    public async Task<ApiMessageResponse> ResendRegistrationCodeAsync(string email)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "api/auth/register/resend");
        request.Content = JsonContent(new { email });
        return await SendAsync<ApiMessageResponse>(request);
    }

    public async Task<ApiMessageResponse> RequestPasswordResetAsync(string email)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "api/auth/forgot-password");
        request.Content = JsonContent(new { email });
        return await SendAsync<ApiMessageResponse>(request);
    }

    public async Task<ApiMessageResponse> ResetPasswordAsync(string token, string newPassword)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "api/auth/reset-password");
        request.Content = JsonContent(new { token, new_password = newPassword });
        return await SendAsync<ApiMessageResponse>(request);
    }

    public async Task<LoginResponse> VerifyRegistrationAsync(string email, string code)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "api/auth/register/verify");
        request.Headers.Add("X-StockWise-Client", "mobile");
        request.Content = JsonContent(new { email, code });
        var result = await SendAsync<LoginResponse>(request);
        AcceptAccessToken(result);
        return result;
    }

    public async Task<LoginResponse> LoginAsync(string email, string password)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "api/auth/login");
        request.Headers.Add("X-StockWise-Client", "mobile");
        request.Content = JsonContent(new { email, password });
        var result = await SendAsync<LoginResponse>(request);
        AcceptAccessToken(result);
        return result;
    }

    public async Task<LoginResponse> LoginWithGoogleAsync(string credential, string nonce)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "api/auth/google");
        request.Headers.Add("X-StockWise-Client", "mobile");
        request.Content = JsonContent(new
        {
            credential,
            nonce,
            mode = "login"
        });
        var result = await SendAsync<LoginResponse>(request);
        AcceptAccessToken(result);
        return result;
    }

    public async Task<LoginResponse> RegisterWithGoogleAsync(
        string credential,
        string nonce,
        string password)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "api/auth/google/register");
        request.Headers.Add("X-StockWise-Client", "mobile");
        request.Content = JsonContent(new { credential, nonce, password });
        var result = await SendAsync<LoginResponse>(request);
        AcceptAccessToken(result);
        return result;
    }

    public async Task<LoginResponse> VerifyTwoFactorAsync(string challengeToken, string code)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "api/auth/verify-2fa");
        request.Headers.Add("X-StockWise-Client", "mobile");
        request.Content = JsonContent(new { challenge_token = challengeToken, code });
        var result = await SendAsync<LoginResponse>(request);
        AcceptAccessToken(result);
        return result;
    }
}
