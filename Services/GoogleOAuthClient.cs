using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace StockWise.Desktop.Services;

internal sealed class GoogleOAuthClient(string clientId, StockWiseApiClient apiClient)
{
    public async Task<GoogleOAuthCredential> AuthenticateAsync(
        CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(clientId))
        {
            throw new GoogleOAuthException("Google sign-in isn't configured.");
        }

        using var timeout = new CancellationTokenSource(TimeSpan.FromMinutes(5));
        using var linkedCancellation = CancellationTokenSource.CreateLinkedTokenSource(
            timeout.Token,
            cancellationToken);
        var state = CreateRandomValue(32);
        var nonce = CreateRandomValue(32);
        var codeVerifier = CreateRandomValue(64);
        var codeChallenge = Base64Url(SHA256.HashData(Encoding.ASCII.GetBytes(codeVerifier)));

        using var listener = new TcpListener(IPAddress.Loopback, 0);
        listener.Start();
        var port = ((IPEndPoint)listener.LocalEndpoint).Port;
        var redirectUri = $"http://127.0.0.1:{port}";
        var authorizationUrl = BuildAuthorizationUrl(
            clientId,
            redirectUri,
            state,
            nonce,
            codeChallenge);
        try
        {
            Process.Start(new ProcessStartInfo(authorizationUrl)
            {
                UseShellExecute = true
            });
        }
        catch (Exception error) when (error is Win32Exception or InvalidOperationException)
        {
            throw new GoogleOAuthException("Couldn't open your browser for Google sign-in.", error);
        }

        var callbackTask = WaitForCallbackAsync(listener, state, linkedCancellation.Token);
        try
        {
            var authorizationCode = await callbackTask;
            cancellationToken.ThrowIfCancellationRequested();
            return await ExchangeCodeAsync(
                authorizationCode,
                redirectUri,
                codeVerifier,
                nonce);
        }
        catch (OperationCanceledException error) when (cancellationToken.IsCancellationRequested)
        {
            throw new GoogleOAuthException("Google sign-in was canceled. You can try again.", error);
        }
        catch (OperationCanceledException error) when (timeout.IsCancellationRequested)
        {
            throw new GoogleOAuthException("Google sign-in timed out. Start again and finish signing in within five minutes.", error);
        }
    }

    private static async Task<string> WaitForCallbackAsync(
        TcpListener listener,
        string expectedState,
        CancellationToken cancellationToken)
    {
        while (true)
        {
            using var client = await listener.AcceptTcpClientAsync(cancellationToken);
            var callback = await ReadCallbackAsync(client, expectedState, cancellationToken);
            if (callback is null)
            {
                continue;
            }

            if (!string.IsNullOrWhiteSpace(callback.Error))
            {
                throw new GoogleOAuthException("Google sign-in was canceled or rejected.");
            }

            if (string.IsNullOrWhiteSpace(callback.Code))
            {
                throw new GoogleOAuthException("Google didn't return an authorization code. Try again.");
            }

            return callback.Code;
        }
    }

    private static async Task<AuthorizationCallback?> ReadCallbackAsync(
        TcpClient client,
        string expectedState,
        CancellationToken cancellationToken)
    {
        await using var stream = client.GetStream();
        using var reader = new StreamReader(
            stream,
            Encoding.ASCII,
            detectEncodingFromByteOrderMarks: false,
            bufferSize: 1024,
            leaveOpen: true);

        var requestLine = await reader.ReadLineAsync(cancellationToken);
        var headerBytes = requestLine?.Length ?? 0;
        if (headerBytes > 16_384)
        {
            await WriteBrowserResponseAsync(stream, "Google sign-in could not be completed. Close this window and try again.", cancellationToken);
            return null;
        }
        while (true)
        {
            var header = await reader.ReadLineAsync(cancellationToken);
            if (header is null || header.Length == 0)
            {
                break;
            }

            headerBytes += header.Length;
            if (headerBytes > 16_384)
            {
                await WriteBrowserResponseAsync(stream, "Google sign-in could not be completed. Close this window and try again.", cancellationToken);
                return null;
            }
        }

        if (requestLine is null)
        {
            return null;
        }

        var parts = requestLine.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length != 3 || parts[0] != "GET" || !parts[2].StartsWith("HTTP/", StringComparison.Ordinal))
        {
            await WriteBrowserResponseAsync(stream, "Google sign-in could not be completed. Close this window and try again.", cancellationToken);
            return null;
        }

        if (!Uri.TryCreate($"http://127.0.0.1{parts[1]}", UriKind.Absolute, out var callbackUri)
            || callbackUri is null)
        {
            await WriteBrowserResponseAsync(stream, "Google sign-in could not be completed. Close this window and try again.", cancellationToken);
            return null;
        }

        var query = ParseQuery(callbackUri.Query);
        var receivedState = query.GetValueOrDefault("state");
        if (string.IsNullOrWhiteSpace(receivedState)
            || !CryptographicOperations.FixedTimeEquals(
                Encoding.UTF8.GetBytes(receivedState),
                Encoding.UTF8.GetBytes(expectedState)))
        {
            await WriteBrowserResponseAsync(stream, "Sign-in verification failed. You can close this window.", cancellationToken);
            return null;
        }

        await WriteBrowserResponseAsync(stream, "Google authorization was received. You can return to StockWise Desktop.", cancellationToken);
        return new AuthorizationCallback(
            query.GetValueOrDefault("code"),
            query.GetValueOrDefault("error"));
    }

    private async Task<GoogleOAuthCredential> ExchangeCodeAsync(
        string authorizationCode,
        string redirectUri,
        string codeVerifier,
        string nonce)
    {
        var idToken = await apiClient.ExchangeGoogleAuthorizationCodeAsync(
            authorizationCode,
            redirectUri,
            codeVerifier);
        var email = ReadEmailClaim(idToken);
        return new GoogleOAuthCredential(idToken, nonce, email);
    }

    private static string ReadEmailClaim(string idToken)
    {
        var pieces = idToken.Split('.');
        if (pieces.Length != 3)
        {
            throw new GoogleOAuthException("Google returned an invalid ID token.");
        }

        try
        {
            using var document = JsonDocument.Parse(Base64UrlDecode(pieces[1]));
            if (document.RootElement.ValueKind != JsonValueKind.Object)
            {
                throw new GoogleOAuthException("Google returned an invalid ID token.");
            }

            if (!document.RootElement.TryGetProperty("email", out var emailElement)
                || emailElement.ValueKind != JsonValueKind.String
                || string.IsNullOrWhiteSpace(emailElement.GetString()))
            {
                throw new GoogleOAuthException("Google didn't include an email address in the sign-in response.");
            }

            return emailElement.GetString()!;
        }
        catch (JsonException error)
        {
            throw new GoogleOAuthException("Google returned an invalid ID token.", error);
        }
        catch (FormatException error)
        {
            throw new GoogleOAuthException("Google returned an invalid ID token.", error);
        }
    }

    private static string BuildAuthorizationUrl(
        string clientId,
        string redirectUri,
        string state,
        string nonce,
        string codeChallenge)
    {
        var query = new Dictionary<string, string>
        {
            ["client_id"] = clientId,
            ["code_challenge"] = codeChallenge,
            ["code_challenge_method"] = "S256",
            ["nonce"] = nonce,
            ["redirect_uri"] = redirectUri,
            ["response_type"] = "code",
            ["scope"] = "openid email profile",
            ["state"] = state,
            ["prompt"] = "select_account"
        };
        var encodedQuery = string.Join("&", query.Select(pair =>
            $"{Uri.EscapeDataString(pair.Key)}={Uri.EscapeDataString(pair.Value)}"));
        return $"https://accounts.google.com/o/oauth2/v2/auth?{encodedQuery}";
    }

    private static async Task WriteBrowserResponseAsync(
        NetworkStream stream,
        string message,
        CancellationToken cancellationToken)
    {
        var html = $"<!doctype html><html><head><meta charset=\"utf-8\"><title>StockWise sign-in</title></head><body><p>{WebUtility.HtmlEncode(message)}</p></body></html>";
        var body = Encoding.UTF8.GetBytes(html);
        var header = Encoding.ASCII.GetBytes(
            $"HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: {body.Length}\r\nConnection: close\r\n\r\n");
        await stream.WriteAsync(header, cancellationToken);
        await stream.WriteAsync(body, cancellationToken);
    }

    private static Dictionary<string, string> ParseQuery(string query)
    {
        var values = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (var pair in query.TrimStart('?').Split('&', StringSplitOptions.RemoveEmptyEntries))
        {
            var separator = pair.IndexOf('=');
            var key = separator < 0 ? pair : pair[..separator];
            var value = separator < 0 ? "" : pair[(separator + 1)..];
            values.TryAdd(
                Uri.UnescapeDataString(key.Replace('+', ' ')),
                Uri.UnescapeDataString(value.Replace('+', ' ')));
        }

        return values;
    }

    private static string CreateRandomValue(int byteCount) =>
        Base64Url(RandomNumberGenerator.GetBytes(byteCount));

    private static string Base64Url(byte[] value) =>
        Convert.ToBase64String(value)
            .TrimEnd('=')
            .Replace('+', '-')
            .Replace('/', '_');

    private static byte[] Base64UrlDecode(string value)
    {
        var base64 = value.Replace('-', '+').Replace('_', '/');
        base64 = base64.PadRight(base64.Length + ((4 - base64.Length % 4) % 4), '=');
        return Convert.FromBase64String(base64);
    }

    private sealed record AuthorizationCallback(string? Code, string? Error);
}

internal sealed record GoogleOAuthCredential(string IdToken, string Nonce, string Email);

internal sealed class GoogleOAuthException(string message, Exception? innerException = null)
    : Exception(message, innerException);
