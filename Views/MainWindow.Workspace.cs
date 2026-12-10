using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using StockWise.Desktop.Models;
using StockWise.Desktop.Services;

namespace StockWise.Desktop;

public partial class MainWindow
{
    private async Task LoadWorkspaceAsync(OrganizationInfo organization)
    {
        if (_apiClient is null)
        {
            WorkspaceStatus.Text = "Sign in again to reconnect.";
            return;
        }

        _activeOrganization = organization;
        TopBarUserRole.Text = $"{organization.Role} · {organization.OrganizationName}";
        ShowPageSkeleton(GetActiveWorkspacePage());
        _presenceTimer.Start();
        _ = SendPresenceHeartbeatAsync();
        _ = PublishMemberLoginAsync(organization);
        _ = TrackUsageAnalyticsPageViewAsync(_activePage);
        var loadVersion = ++_organizationLoadVersion;
        WorkspaceStatus.Text = $"Loading {organization.OrganizationName}…";
        try
        {
            var products = await _apiClient.GetInventoryAsync(organization.OrganizationId);
            if (loadVersion != _organizationLoadVersion)
            {
                return;
            }

            _products = products;
            if (_accountSettings is null)
            {
                try
                {
                    _accountSettings = await _apiClient.GetAccountSettingsAsync();
                    ApplyWorkspaceTheme(_accountSettings.Theme);
                }
                catch (StockWiseApiException)
                {
                    ApplyWorkspaceTheme("dark");
                }
            }
            InventoryGrid.ItemsSource = _products;
            RecentInventoryGrid.ItemsSource = _products
                .OrderByDescending(product => product.ProductId)
                .Take(5)
                .ToList();
            LowStockGrid.ItemsSource = _products
                .Where(product => product.Quantity <= product.ReorderPoint)
                .OrderBy(product => product.Quantity == 0 ? 0 : 1)
                .ThenBy(product => product.Quantity)
                .Take(5)
                .ToList();
            UnitsMetric.Text = _products.Sum(product => (long)product.Quantity).ToString("N0");
            LowStockMetric.Text = _products.Count(product =>
                product.Quantity > 0 && product.Quantity <= product.ReorderPoint)
                .ToString("N0");
            CriticalMetric.Text = _products.Count(product => product.Quantity == 0)
                .ToString("N0");
            InventoryCountText.Text = $"{_products.Count:N0} products in {organization.OrganizationName}";
            UpdateDashboardMetrics();
            CollectionViewSource.GetDefaultView(InventoryGrid.ItemsSource)?.Refresh();
            CollectionViewSource.GetDefaultView(RecentInventoryGrid.ItemsSource)?.Refresh();
            WorkspaceStatus.Text = $"Connected · {organization.OrganizationName} · {DateTime.Now:t}";
            if (_activePage == "Dashboard")
            {
                await LoadDashboardPageAsync();
            }
            else if (_activePage == "Inventory")
            {
                await LoadInventoryPageAsync();
            }
            else if (_activePage == "Orders")
            {
                await LoadOrdersPageAsync();
            }
            else if (_activePage == "Sales")
            {
                await LoadSalesPageAsync();
            }
            else if (_activePage == "Reports")
            {
                await LoadReportsPageAsync();
            }
            else if (_activePage == "Users")
            {
                await LoadUsersPageAsync();
            }
            else if (_activePage == "Settings")
            {
                await LoadSettingsPageAsync();
            }

            try
            {
                await RefreshNotificationBadgeAsync();
            }
            catch (StockWiseApiException error)
            {
                WorkspaceStatus.Text =
                    $"Connected · {organization.OrganizationName} · Notifications unavailable: {error.Message}";
            }
        }
        catch (StockWiseApiException error)
        {
            if (loadVersion != _organizationLoadVersion)
            {
                return;
            }

            _products = [];
            InventoryGrid.ItemsSource = _products;
            RecentInventoryGrid.ItemsSource = _products;
            LowStockGrid.ItemsSource = _products;
            UnitsMetric.Text = "—";
            LowStockMetric.Text = "—";
            CriticalMetric.Text = "—";
            WorkspaceStatus.Text = error.Message;
            ShowWorkspacePageError(GetActiveWorkspacePage(), error.Message);
        }
    }

    private void MainWindow_OnPreviewKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.F11 && Keyboard.Modifiers == ModifierKeys.None)
        {
            ToggleFullScreen();
            e.Handled = true;
            return;
        }

        if (e.Key == Key.K && Keyboard.Modifiers == ModifierKeys.Control)
        {
            GlobalSearchBox.Focus();
            GlobalSearchBox.SelectAll();
            e.Handled = true;
        }
    }

    private void GlobalSearchBox_OnTextChanged(object sender, TextChangedEventArgs e)
    {
        GlobalSearchPlaceholder.Visibility = string.IsNullOrEmpty(GlobalSearchBox.Text)
            && !GlobalSearchBox.IsKeyboardFocused
            ? Visibility.Visible
            : Visibility.Collapsed;
    }

    private void GlobalSearchBox_OnGotKeyboardFocus(object sender, RoutedEventArgs e)
    {
        GlobalSearchPlaceholder.Visibility = Visibility.Collapsed;
    }

    private void GlobalSearchBox_OnLostKeyboardFocus(object sender, RoutedEventArgs e)
    {
        GlobalSearchPlaceholder.Visibility = string.IsNullOrEmpty(GlobalSearchBox.Text)
            ? Visibility.Visible
            : Visibility.Collapsed;
    }

    private async void GlobalSearchBox_OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key != Key.Enter)
        {
            return;
        }

        e.Handled = true;
        var query = GlobalSearchBox.Text.Trim();
        if (query.Length == 0)
        {
            return;
        }

        var normalized = query.ToLowerInvariant();
        if (normalized.StartsWith("dashboard", StringComparison.Ordinal)
            || normalized == "home")
        {
            DashboardNavButton_OnClick(sender, new RoutedEventArgs());
        }
        else if (normalized.StartsWith("orders", StringComparison.Ordinal)
            || normalized.StartsWith("purchase", StringComparison.Ordinal))
        {
            OrdersNavButton_OnClick(sender, new RoutedEventArgs());
        }
        else if (normalized.StartsWith("sales", StringComparison.Ordinal)
            || normalized.StartsWith("checkout", StringComparison.Ordinal))
        {
            SalesNavButton_OnClick(sender, new RoutedEventArgs());
        }
        else if (normalized.StartsWith("reports", StringComparison.Ordinal)
            || normalized.StartsWith("analytics", StringComparison.Ordinal))
        {
            ReportsNavButton_OnClick(sender, new RoutedEventArgs());
        }
        else if (normalized.StartsWith("users", StringComparison.Ordinal)
            || normalized.StartsWith("members", StringComparison.Ordinal)
            || normalized.StartsWith("team", StringComparison.Ordinal))
        {
            UsersNavButton_OnClick(sender, new RoutedEventArgs());
        }
        else if (normalized.StartsWith("settings", StringComparison.Ordinal)
            || normalized.StartsWith("preferences", StringComparison.Ordinal)
            || normalized.StartsWith("security", StringComparison.Ordinal)
            || normalized.StartsWith("billing", StringComparison.Ordinal)
            || normalized.StartsWith("profile", StringComparison.Ordinal))
        {
            SettingsNavButton_OnClick(sender, new RoutedEventArgs());
        }
        else
        {
            _activePage = "Inventory";
            ShowWorkspacePage(InventoryPage);
            await LoadInventoryPageAsync();
            if (_workspaceSearchBox is not null)
            {
                var inventoryQuery = normalized == "inventory"
                    ? ""
                    : normalized.StartsWith("inventory ", StringComparison.Ordinal)
                        ? query["inventory ".Length..]
                        : query;
                _workspaceSearchBox.Text = inventoryQuery;
            }
        }
    }

    private async void WorkspaceNotificationsButton_OnClick(object sender, RoutedEventArgs e)
    {
        await ShowNotificationsAsync();
    }

    private void InventorySearchBox_OnTextChanged(object sender, TextChangedEventArgs e)
    {
        if (InventoryGrid.ItemsSource is null)
        {
            return;
        }

        var query = InventorySearchBox.Text.Trim();
        var view = CollectionViewSource.GetDefaultView(InventoryGrid.ItemsSource);
        view.Filter = item =>
        {
            if (item is not ProductInfo product)
            {
                return false;
            }

            return query.Length == 0
                || product.ProductName.Contains(query, StringComparison.OrdinalIgnoreCase)
                || product.Sku.Contains(query, StringComparison.OrdinalIgnoreCase)
                || (product.CategoryName?.Contains(query, StringComparison.OrdinalIgnoreCase) ?? false);
        };
        view.Refresh();
    }

    private async void RefreshButton_OnClick(object sender, RoutedEventArgs e)
    {
        if (OrganizationComboBox.SelectedItem is OrganizationInfo organization)
        {
            await LoadWorkspaceAsync(organization);
        }
    }

    private async void DashboardNavButton_OnClick(object sender, RoutedEventArgs e)
    {
        if (!EnsureOrganizationSelected()) return;
        _activePage = "Dashboard";
        ShowWorkspacePage(DashboardPage);
        SelectNavigation(DashboardNavButton, InventoryNavButton, OrdersNavButton,
            SalesNavButton, ReportsNavButton, UsersNavButton, SettingsNavButton);
        await LoadDashboardPageAsync();
    }

    private async void InventoryNavButton_OnClick(object sender, RoutedEventArgs e)
    {
        if (!EnsureOrganizationSelected()) return;
        _activePage = "Inventory";
        ShowWorkspacePage(InventoryPage);
        SelectNavigation(InventoryNavButton, DashboardNavButton, OrdersNavButton,
            SalesNavButton, ReportsNavButton, UsersNavButton, SettingsNavButton);
        await LoadInventoryPageAsync();
        if (_workspaceSearchBox is not null && !string.IsNullOrWhiteSpace(GlobalSearchBox.Text))
        {
            _workspaceSearchBox.Text = GlobalSearchBox.Text;
        }
    }

    private async void OrdersNavButton_OnClick(object sender, RoutedEventArgs e)
    {
        if (!EnsureOrganizationSelected()) return;
        _activePage = "Orders";
        ShowWorkspacePage(OrdersPage);
        await LoadOrdersPageAsync();
    }

    private async void SalesNavButton_OnClick(object sender, RoutedEventArgs e)
    {
        if (!EnsureOrganizationSelected()) return;
        _activePage = "Sales";
        ShowWorkspacePage(SalesPage);
        await LoadSalesPageAsync();
    }

    private async void ReportsNavButton_OnClick(object sender, RoutedEventArgs e)
    {
        if (!EnsureOrganizationSelected()) return;
        _activePage = "Reports";
        ShowWorkspacePage(ReportsPage);
        await LoadReportsPageAsync();
    }

    private async void UsersNavButton_OnClick(object sender, RoutedEventArgs e)
    {
        if (!EnsureOrganizationSelected()) return;
        _activePage = "Users";
        ShowWorkspacePage(UsersPage);
        await LoadUsersPageAsync();
    }

    private async void SettingsNavButton_OnClick(object sender, RoutedEventArgs e)
    {
        _activePage = "Settings";
        ShowWorkspacePage(SettingsPage);
        await LoadSettingsPageAsync();
    }

    private bool EnsureOrganizationSelected()
    {
        if (_activeOrganization is not null) return true;
        WorkspaceStatus.Text = "Create or join an organization to open this page.";
        return false;
    }

    private void ShowWorkspacePage(System.Windows.Controls.Grid page)
    {
        _ = TrackUsageAnalyticsPageViewAsync(_activePage);
        DashboardPage.Visibility = Visibility.Collapsed;
        InventoryPage.Visibility = Visibility.Collapsed;
        OrdersPage.Visibility = Visibility.Collapsed;
        SalesPage.Visibility = Visibility.Collapsed;
        ReportsPage.Visibility = Visibility.Collapsed;
        UsersPage.Visibility = Visibility.Collapsed;
        SettingsPage.Visibility = Visibility.Collapsed;
        page.Visibility = Visibility.Visible;
        ShowPageSkeleton(page);
        page.Opacity = 0;
        page.BeginAnimation(
            UIElement.OpacityProperty,
            new DoubleAnimation(0, 1, TimeSpan.FromMilliseconds(180))
            {
                EasingFunction = new QuadraticEase { EasingMode = EasingMode.EaseOut }
            });

        SelectNavigation(
            page == DashboardPage ? DashboardNavButton :
            page == InventoryPage ? InventoryNavButton :
            page == OrdersPage ? OrdersNavButton :
            page == SalesPage ? SalesNavButton :
            page == ReportsPage ? ReportsNavButton :
            page == UsersPage ? UsersNavButton : SettingsNavButton,
            DashboardNavButton, InventoryNavButton, OrdersNavButton,
            SalesNavButton, ReportsNavButton, UsersNavButton, SettingsNavButton);
    }

    private System.Windows.Controls.Grid GetActiveWorkspacePage() => _activePage switch
    {
        "Inventory" => InventoryPage,
        "Orders" => OrdersPage,
        "Sales" => SalesPage,
        "Reports" => ReportsPage,
        "Users" => UsersPage,
        "Settings" => SettingsPage,
        _ => DashboardPage
    };

    private async void PresenceTimer_OnTick(object? sender, EventArgs e)
    {
        await SendPresenceHeartbeatAsync();
    }

    private async Task SendPresenceHeartbeatAsync()
    {
        var apiClient = _apiClient;
        var organization = _activeOrganization;
        if (apiClient is null || organization is null || _presenceRequestInFlight)
        {
            return;
        }

        _presenceRequestInFlight = true;
        try
        {
            await apiClient.HeartbeatOrganizationPresenceAsync(
                organization.OrganizationId);
            _presenceFailureLogged = false;
        }
        catch (StockWiseApiException error)
        {
            if (!_presenceFailureLogged)
            {
                System.Diagnostics.Trace.TraceWarning(
                    "Could not update organization presence: {0}",
                    error.Message);
                _presenceFailureLogged = true;
            }
        }
        finally
        {
            _presenceRequestInFlight = false;
        }
    }

    private async Task PublishMemberLoginAsync(OrganizationInfo organization)
    {
        var apiClient = _apiClient;
        if (organization.Role.Equals("owner", StringComparison.OrdinalIgnoreCase)
            || !_memberLoginOrganizations.Add(organization.OrganizationId)
            || apiClient is null)
        {
            return;
        }

        try
        {
            await apiClient.PublishOrganizationMemberLoginAsync(
                organization.OrganizationId);
        }
        catch (StockWiseApiException error)
        {
            _memberLoginOrganizations.Remove(organization.OrganizationId);
            System.Diagnostics.Trace.TraceWarning(
                "Could not publish the organization member login: {0}",
                error.Message);
        }
    }

    private async Task TrackUsageAnalyticsPageViewAsync(string pageName)
    {
        var organization = _activeOrganization;
        var apiClient = _apiClient;
        if (organization is null || apiClient is null)
        {
            return;
        }

        var page = pageName switch
        {
            "Dashboard" => "dashboard",
            "Inventory" => "inventory",
            "Orders" => "orders",
            "Reports" => "reports",
            "Settings" => "settings",
            "Users" => "users",
            _ => null
        };
        var viewKey = $"{organization.OrganizationId}:{pageName}";
        if (_lastUsageAnalyticsViewKey == viewKey)
        {
            return;
        }

        _lastUsageAnalyticsViewKey = viewKey;
        if (page is null)
        {
            return;
        }

        try
        {
            if (!_usageAnalyticsEnabled.HasValue)
            {
                _usageAnalyticsEnabled =
                    (await apiClient.GetUsageAnalyticsConsentAsync()).Enabled;
            }

            if (_usageAnalyticsEnabled == true)
            {
                await apiClient.RecordUsageAnalyticsPageViewAsync(
                    organization.OrganizationId,
                    page);
            }
        }
        catch (StockWiseApiException error)
        {
            System.Diagnostics.Trace.TraceWarning(
                "Could not record anonymous page usage: {0}",
                error.Message);
        }
    }

    private static void SelectNavigation(Button selected, params Button[] inactive)
    {
        selected.Background = (Brush)Application.Current.FindResource("ActiveNavigationBrush");
        selected.BorderBrush = (Brush)Application.Current.FindResource("ActiveNavigationBorderBrush");
        selected.BorderThickness = new Thickness(1);
        SetNavigationContentBrushes(
            selected,
            (Brush)Application.Current.FindResource("AccentBrush"),
            (Brush)Application.Current.FindResource("PrimaryTextBrush"));
        foreach (var button in inactive)
        {
            if (button == selected)
            {
                continue;
            }
            button.ClearValue(BackgroundProperty);
            button.ClearValue(BorderBrushProperty);
            button.ClearValue(ForegroundProperty);
            button.ClearValue(BorderThicknessProperty);
            SetNavigationContentBrushes(
                button,
                (Brush)Application.Current.FindResource("MutedBrush"),
                (Brush)Application.Current.FindResource("MutedBrush"));
        }
    }

    private static void SetNavigationContentBrushes(Button button, Brush iconBrush, Brush labelBrush)
    {
        if (button.Content is not System.Windows.Controls.StackPanel content
            || content.Children.Count < 2
            || content.Children[0] is not System.Windows.Controls.TextBlock icon
            || content.Children[1] is not System.Windows.Controls.TextBlock label)
        {
            return;
        }

        icon.Foreground = iconBrush;
        label.Foreground = labelBrush;
    }
}
