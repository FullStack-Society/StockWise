using System.Windows;
using StockWise.Desktop.Models;
using StockWise.Desktop.Services;

namespace StockWise.Desktop;

public partial class MainWindow : Window
{
    private const string DefaultApiServerUrl = "http://127.0.0.1:8000";
    private static string ApiServerUrl =>
        Environment.GetEnvironmentVariable("STOCKWISE_API_URL") ?? DefaultApiServerUrl;

    private StockWiseApiClient? _apiClient;
    private AccountInfo? _account;
    private string? _challengeToken;
    private string? _registrationEmail;
    private IReadOnlyList<ProductInfo> _products = [];
    private bool _changingOrganization;
    private bool _authenticationInProgress;
    private int _organizationLoadVersion;

    public MainWindow()
    {
        InitializeComponent();
    }
}
