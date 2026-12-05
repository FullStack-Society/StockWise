using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Input;
using System.Windows.Media;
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
            InventoryGrid.ItemsSource = _products;
            RecentInventoryGrid.ItemsSource = _products
                .OrderByDescending(product => product.ProductId)
                .Take(5)
                .ToList();
            LowStockGrid.ItemsSource = _products
                .Where(product => product.Quantity <= 50)
                .OrderBy(product => product.Quantity > 25 ? 1 : 0)
                .ThenBy(product => product.Quantity)
                .Take(5)
                .ToList();
            UnitsMetric.Text = _products.Sum(product => (long)product.Quantity).ToString("N0");
            LowStockMetric.Text = _products.Count(product =>
                product.Quantity > 25 && product.Quantity <= 50)
                .ToString("N0");
            CriticalMetric.Text = _products.Count(product => product.Quantity <= 25)
                .ToString("N0");
            InventoryCountText.Text = $"{_products.Count:N0} products in {organization.OrganizationName}";
            CollectionViewSource.GetDefaultView(InventoryGrid.ItemsSource)?.Refresh();
            CollectionViewSource.GetDefaultView(RecentInventoryGrid.ItemsSource)?.Refresh();
            WorkspaceStatus.Text = $"Connected · {organization.OrganizationName} · {DateTime.Now:t}";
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
        }
    }

    private void GlobalSearchBox_OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key != Key.Enter)
        {
            return;
        }

        e.Handled = true;
        InventorySearchBox.Text = GlobalSearchBox.Text;
        InventoryNavButton_OnClick(sender, new RoutedEventArgs());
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

    private void DashboardNavButton_OnClick(object sender, RoutedEventArgs e)
    {
        ShowWorkspacePage(DashboardPage);
        SelectNavigation(DashboardNavButton, InventoryNavButton, OrdersNavButton,
            SalesNavButton, ReportsNavButton, UsersNavButton, SettingsNavButton);
    }

    private void InventoryNavButton_OnClick(object sender, RoutedEventArgs e)
    {
        ShowWorkspacePage(InventoryPage);
        SelectNavigation(InventoryNavButton, DashboardNavButton, OrdersNavButton,
            SalesNavButton, ReportsNavButton, UsersNavButton, SettingsNavButton);
    }

    private void OrdersNavButton_OnClick(object sender, RoutedEventArgs e) =>
        ShowWorkspacePage(OrdersPage);

    private void SalesNavButton_OnClick(object sender, RoutedEventArgs e) =>
        ShowWorkspacePage(SalesPage);

    private void ReportsNavButton_OnClick(object sender, RoutedEventArgs e) =>
        ShowWorkspacePage(ReportsPage);

    private void UsersNavButton_OnClick(object sender, RoutedEventArgs e) =>
        ShowWorkspacePage(UsersPage);

    private void SettingsNavButton_OnClick(object sender, RoutedEventArgs e) =>
        ShowWorkspacePage(SettingsPage);

    private void ShowWorkspacePage(System.Windows.Controls.Grid page)
    {
        DashboardPage.Visibility = Visibility.Collapsed;
        InventoryPage.Visibility = Visibility.Collapsed;
        OrdersPage.Visibility = Visibility.Collapsed;
        SalesPage.Visibility = Visibility.Collapsed;
        ReportsPage.Visibility = Visibility.Collapsed;
        UsersPage.Visibility = Visibility.Collapsed;
        SettingsPage.Visibility = Visibility.Collapsed;
        page.Visibility = Visibility.Visible;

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

    private static void SelectNavigation(Button selected, params Button[] inactive)
    {
        selected.Background = new SolidColorBrush(Color.FromArgb(23, 255, 255, 255));
        selected.BorderBrush = new SolidColorBrush(Color.FromArgb(46, 255, 255, 255));
        selected.Foreground = Brushes.White;
        foreach (var button in inactive)
        {
            if (button == selected)
            {
                continue;
            }
            button.ClearValue(BackgroundProperty);
            button.ClearValue(BorderBrushProperty);
            button.ClearValue(ForegroundProperty);
        }
    }
}
