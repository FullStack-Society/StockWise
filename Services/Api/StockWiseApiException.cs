namespace StockWise.Desktop.Services;

public sealed class StockWiseApiException(string message) : Exception(message);
