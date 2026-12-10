using System.Collections.ObjectModel;
using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Media.Imaging;
using Microsoft.Win32;
using StockWise.Desktop.Models;
using StockWise.Desktop.Services;

namespace StockWise.Desktop;

public partial class MainWindow
{

    private async Task ReloadWorkspaceDataAsync()
    {
        if (_apiClient is null || _activeOrganization is null)
        {
            return;
        }
        try
        {
            _products = await _apiClient.GetInventoryAsync(_activeOrganization.OrganizationId);
            UpdateDashboardMetrics();
            if (_activePage == "Inventory")
            {
                await LoadInventoryPageAsync();
            }
            else if (_activePage == "Dashboard")
            {
                await LoadDashboardPageAsync();
            }
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(error.Message);
        }
    }

    private void SetWorkspaceStatus(string message)
    {
        WorkspaceStatus.Text = message;
    }
}
