using System.Windows;
using System.Windows.Controls;
using System.Windows.Threading;
using StockWise.Desktop.Models;
using StockWise.Desktop.Services;

namespace StockWise.Desktop;

public partial class MainWindow : Window
{
#if DEBUG
    private const string DefaultApiServerUrl = "http://127.0.0.1:8000";
#else
    private const string DefaultApiServerUrl = "https://application-ueeu.onrender.com";
#endif
    private static string ApiServerUrl =>
        Environment.GetEnvironmentVariable("STOCKWISE_API_URL") ?? DefaultApiServerUrl;

    private StockWiseApiClient? _apiClient;
    private AccountInfo? _account;
    private string? _challengeToken;
    private string? _registrationEmail;
    private IReadOnlyList<ProductInfo> _products = [];
    private IReadOnlyList<CategoryInfo> _inventoryCategories = [];
    private OrganizationInfo? _activeOrganization;
    private AccountSettingsInfo? _accountSettings;
    private AccountSecurityStatusInfo? _accountSecurityStatus;
    private IReadOnlyList<OrganizationInfo> _organizations = [];
    private InventoryDefaultsInfo? _inventoryDefaults;
    private SecurityPrivacyPreferencesInfo? _securityPrivacyPreferences;
    private bool? _usageAnalyticsEnabled;
    private IReadOnlyList<PurchaseOrderInfo> _purchaseOrders = [];
    private IReadOnlyList<OrganizationMemberInfo> _organizationMembers = [];
    private TextBox? _workspaceSearchBox;
    private DataGrid? _workspaceInventoryGrid;
    private readonly DispatcherTimer _presenceTimer = new();
    private readonly HashSet<int> _memberLoginOrganizations = new();
    private string _activePage = "Dashboard";
    private string? _lastUsageAnalyticsViewKey;
    private int _dashboardDays = 7;
    private bool _changingOrganization;
    private bool _authenticationInProgress;
    private bool _presenceRequestInFlight;
    private bool _presenceFailureLogged;
    private int _organizationLoadVersion;
    private bool _isFullScreen;
    private WindowStyle _windowedStyle;
    private ResizeMode _windowedResizeMode;
    private WindowState _windowedState;
    private Rect _windowedBounds;

    public MainWindow()
    {
        InitializeComponent();
        ApplyWorkspaceTheme("dark");

        var workArea = SystemParameters.WorkArea;
        MinWidth = Math.Min(MinWidth, workArea.Width);
        MinHeight = Math.Min(MinHeight, workArea.Height);
        Width = Math.Min(Width, workArea.Width);
        Height = Math.Min(Height, workArea.Height);
        WindowStartupLocation = WindowStartupLocation.Manual;
        Left = workArea.Left + (workArea.Width - Width) / 2;
        Top = workArea.Top + (workArea.Height - Height) / 2;
        ToggleFullScreen();
        Loaded += MainWindow_OnLoaded;
        _presenceTimer.Interval = TimeSpan.FromSeconds(30);
        _presenceTimer.Tick += PresenceTimer_OnTick;
        Closed += (_, _) => _presenceTimer.Stop();
    }

    private async void MainWindow_OnLoaded(object sender, RoutedEventArgs e)
    {
        Loaded -= MainWindow_OnLoaded;
        var session = RememberedSessionStore.Load();
        if (session is null) return;

        _apiClient?.Dispose();
        _apiClient = new StockWiseApiClient(ApiServerUrl);
        _apiClient.RestoreAccessToken(session.AccessToken, session.Email);
        _account = new AccountInfo { Email = session.Email, Name = session.Email };
        try
        {
            await _apiClient.GetOrganizationsAsync(session.Email);
            await LoadOrganizationsAsync(session.Email);
        }
        catch (Exception error) when (error is StockWiseApiException or ArgumentException)
        {
            if (error is StockWiseApiException
                && error.Message.Contains("session has expired", StringComparison.OrdinalIgnoreCase))
            {
                RememberedSessionStore.Clear();
            }
            _apiClient.Dispose();
            _apiClient = null;
            _account = null;
            LoginView.Visibility = Visibility.Visible;
            LoginMessage.Text = error.Message.Contains("session has expired", StringComparison.OrdinalIgnoreCase)
                ? "Your saved session expired. Sign in again."
                : "Couldn't verify the saved session. Check your connection, then sign in again.";
        }
    }

    private void ToggleFullScreen()
    {
        if (!_isFullScreen)
        {
            _windowedStyle = WindowStyle;
            _windowedResizeMode = ResizeMode;
            _windowedState = WindowState;
            _windowedBounds = new Rect(Left, Top, Width, Height);

            WindowState = WindowState.Normal;
            ResizeMode = ResizeMode.NoResize;
            WindowStyle = WindowStyle.None;
            WindowState = WindowState.Maximized;
            _isFullScreen = true;
            return;
        }

        WindowState = WindowState.Normal;
        WindowStyle = _windowedStyle;
        ResizeMode = _windowedResizeMode;

        if (_windowedState == WindowState.Normal)
        {
            Left = _windowedBounds.Left;
            Top = _windowedBounds.Top;
            Width = _windowedBounds.Width;
            Height = _windowedBounds.Height;
        }

        WindowState = _windowedState;
        _isFullScreen = false;
    }
}
