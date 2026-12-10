using System.Net;
using System.Text.Json;

namespace StockWise.Desktop.Services;

internal static class ApiErrorMessageParser
{
    public static string Read(HttpStatusCode statusCode, string responseBody)
    {
        try
        {
            using var document = JsonDocument.Parse(responseBody);
            if (document.RootElement.TryGetProperty("detail", out var detail))
            {
                if (detail.ValueKind == JsonValueKind.String)
                {
                    return detail.GetString() ?? "The request was rejected.";
                }

                if (detail.ValueKind == JsonValueKind.Array)
                {
                    var messages = detail.EnumerateArray()
                        .Select(item =>
                        {
                            var message = item.TryGetProperty("msg", out var msg)
                                ? msg.GetString()
                                : null;
                            var location = item.TryGetProperty("loc", out var loc)
                                && loc.ValueKind == JsonValueKind.Array
                                    ? string.Join(".", loc.EnumerateArray()
                                        .Skip(1)
                                        .Select(part => part.ToString()))
                                    : "";
                            return string.IsNullOrWhiteSpace(location)
                                ? message ?? "Invalid value"
                                : $"{location}: {message ?? "Invalid value"}";
                        });
                    return string.Join("; ", messages);
                }
            }
        }
        catch (JsonException)
        {
            // Use the status-specific message below when the API did not return JSON.
        }

        return statusCode switch
        {
            HttpStatusCode.Unauthorized => "Your sign-in details are invalid or your session has expired.",
            HttpStatusCode.Forbidden => "Your account doesn't have access to this organization or action.",
            HttpStatusCode.NotFound => "The requested StockWise resource was not found.",
            HttpStatusCode.Conflict => "This request conflicts with existing StockWise data.",
            HttpStatusCode.UnprocessableEntity => "Check the submitted values and try again.",
            _ when (int)statusCode >= 500 => "The StockWise server had a problem. Please try again.",
            _ => $"The StockWise server rejected the request ({(int)statusCode})."
        };
    }
}
