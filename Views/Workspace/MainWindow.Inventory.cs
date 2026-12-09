using System.Collections.ObjectModel;
using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Data;
using System.Windows.Media.Imaging;
using Microsoft.Win32;
using StockWise.Desktop.Models;
using StockWise.Desktop.Services;

namespace StockWise.Desktop;

public partial class MainWindow
{

    private async Task LoadInventoryPageAsync()
    {
        if (_apiClient is null)
        {
            return;
        }

        var organization = RequireOrganization();
        IReadOnlyList<CategoryInfo> categories = [];
        try
        {
            categories = await _apiClient.GetCategoriesAsync(organization.OrganizationId);
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(
                $"Inventory loaded, but categories are unavailable: {error.Message}");
        }

        BuildInventoryPage(categories);
    }

    private void BuildInventoryPage(IReadOnlyList<CategoryInfo> categories)
    {
        _inventoryCategories = categories;
        var root = BeginPage(
            InventoryPage,
            "Inventory",
            "Manage current on-hand quantities across your business.");

        var toolbar = new WrapPanel { Margin = new Thickness(0, 0, 0, 8) };
        root.Children.Add(toolbar);
        AddButton(toolbar, "Add product", async (_, _) => await ShowProductDialogAsync(null), true);
        var editSelectedButton = AddButton(toolbar, "Edit selected", async (_, _) =>
        {
            if (_workspaceInventoryGrid?.SelectedItem is ProductInfo product)
            {
                await ShowProductDialogAsync(product);
            }
            else
            {
                SetWorkspaceStatus("Select a product to edit.");
            }
        });
        var deleteSelectedButton = AddButton(toolbar, "Delete selected", async (_, _) =>
        {
            var selected = _workspaceInventoryGrid?.SelectedItems
                .OfType<ProductInfo>()
                .ToList() ?? [];
            if (selected.Count == 1)
            {
                await DeleteProductAsync(selected[0]);
            }
            else if (selected.Count > 1)
            {
                await DeleteSelectedProductsAsync(selected);
            }
            else
            {
                SetWorkspaceStatus("Select one or more products to delete.");
            }
        });
        var issueStockButton = AddButton(toolbar, "Issue stock", async (_, _) =>
        {
            if (_workspaceInventoryGrid?.SelectedItem is ProductInfo product)
            {
                await ShowStockDialogAsync(product, "OUT");
            }
            else
            {
                SetWorkspaceStatus("Select a product first.");
            }
        });
        var adjustStockButton = AddButton(toolbar, "Adjust stock", async (_, _) =>
        {
            if (_workspaceInventoryGrid?.SelectedItem is ProductInfo product)
            {
                await ShowStockDialogAsync(product, "ADJUST");
            }
            else
            {
                SetWorkspaceStatus("Select a product first.");
            }
        });
        var stocktakeButton = AddButton(toolbar, "Stocktake", async (_, _) =>
        {
            if (_workspaceInventoryGrid?.SelectedItem is ProductInfo product)
            {
                await ShowStocktakeDialogAsync(product);
            }
            else
            {
                SetWorkspaceStatus("Select a product first.");
            }
        });
        AddButton(toolbar, "Categories", async (_, _) => await ShowCategoriesDialogAsync(categories));
        AddButton(toolbar, "History", async (_, _) => await ShowInventoryHistoryAsync());
        AddButton(toolbar, "Import CSV", async (_, _) => await ImportInventoryCsvAsync(categories));
        AddButton(toolbar, "Export CSV", (_, _) => ExportInventoryCsv());

        var filters = new WrapPanel { Margin = new Thickness(0, 0, 0, 8) };
        root.Children.Add(filters);
        var search = new TextBox
        {
            Width = 260,
            Height = 34,
            Margin = new Thickness(0, 0, 8, 8),
            Padding = new Thickness(8, 5, 8, 5),
            ToolTip = "Search product name, SKU, or category"
        };
        filters.Children.Add(search);
        _workspaceSearchBox = search;
        var categoryFilter = new ComboBox
        {
            Width = 180,
            Height = 34,
            Margin = new Thickness(0, 0, 8, 8),
            ItemsSource = new[] { "All categories" }.Concat(categories.Select(item => item.CategoryName)).ToList(),
            SelectedIndex = 0
        };
        filters.Children.Add(categoryFilter);
        var statusFilter = new ComboBox
        {
            Width = 160,
            Height = 34,
            Margin = new Thickness(0, 0, 8, 8),
            ItemsSource = new[] { "All stock", "In stock", "Low stock", "Critical" },
            SelectedIndex = 0
        };
        filters.Children.Add(statusFilter);

        var grid = CreateDataGrid();
        grid.SelectionMode = DataGridSelectionMode.Extended;
        grid.SelectionUnit = DataGridSelectionUnit.FullRow;
        grid.MinHeight = 0;
        grid.MaxHeight = 420;
        AddColumn(grid, "PRODUCT", nameof(ProductInfo.ProductName), width: new DataGridLength(2, DataGridLengthUnitType.Star));
        AddColumn(grid, "SKU", nameof(ProductInfo.Sku));
        AddColumn(grid, "CATEGORY", nameof(ProductInfo.CategoryDisplay));
        AddColumn(grid, "PRICE", nameof(ProductInfo.Price), "C2");
        AddColumn(grid, "QUANTITY", nameof(ProductInfo.Quantity));
        AddColumn(grid, "REORDER AT", nameof(ProductInfo.ReorderPoint));
        AddColumn(grid, "STATUS", nameof(ProductInfo.StockStatus));
        root.Children.Add(CreateWorkspaceCard(grid));
        _workspaceInventoryGrid = grid;
        var selectionActionButtons = new[]
        {
            editSelectedButton,
            deleteSelectedButton,
            issueStockButton,
            adjustStockButton,
            stocktakeButton
        };
        root.PreviewMouseDown += (_, args) =>
        {
            var source = args.OriginalSource as DependencyObject;
            var clickedProduct = ItemsControl.ContainerFromElement(grid, source) is DataGridRow;
            var clickedSelectionAction = selectionActionButtons.Any(button => IsInsideElement(source, button));
            if (!clickedProduct && !clickedSelectionAction)
            {
                grid.UnselectAll();
            }
        };

        var stats = new UniformGrid { Columns = 3, Margin = new Thickness(0, 12, 0, 0) };
        root.Children.Add(stats);
        AddDashboardCard(
            stats,
            "INVENTORY VALUE",
            _products.Sum(product => product.Quantity * product.Price).ToString("C2"),
            "Current on-hand value",
            blackBackground: true);
        AddDashboardCard(
            stats,
            "NEEDS RESTOCK",
            _products.Count(product => product.Quantity <= product.ReorderPoint).ToString("N0"),
            "At or below reorder point",
            blackBackground: true);
        var latestUpdate = _products
            .Select(product => DateTime.TryParse(
                product.UpdatedAt,
                CultureInfo.InvariantCulture,
                DateTimeStyles.AssumeUniversal,
                out var updatedAt)
                ? updatedAt.ToLocalTime()
                : DateTime.MinValue)
            .DefaultIfEmpty(DateTime.MinValue)
            .Max();
        var lastUpdate = latestUpdate == DateTime.MinValue
            ? "No data"
            : latestUpdate.ToString("g", CultureInfo.CurrentCulture);
        AddDashboardCard(stats, "LAST STOCK UPDATE", lastUpdate, "Most recent product change", blackBackground: true);

        void ApplyFilters()
        {
            var view = CollectionViewSource.GetDefaultView(_products);
            var query = search.Text.Trim();
            var category = categoryFilter.SelectedItem?.ToString();
            var status = statusFilter.SelectedItem?.ToString();
            view.Filter = value =>
            {
                if (value is not ProductInfo product)
                {
                    return false;
                }
                var textMatch = query.Length == 0
                    || product.ProductName.Contains(query, StringComparison.OrdinalIgnoreCase)
                    || product.Sku.Contains(query, StringComparison.OrdinalIgnoreCase)
                    || (product.CategoryName?.Contains(query, StringComparison.OrdinalIgnoreCase) ?? false);
                var categoryMatch = category is null || category == "All categories"
                    || string.Equals(category, product.CategoryName ?? "Uncategorized", StringComparison.OrdinalIgnoreCase);
                var statusMatch = status is null || status == "All stock"
                    || string.Equals(status, product.StockStatus, StringComparison.OrdinalIgnoreCase);
                return textMatch && categoryMatch && statusMatch;
            };
            view.Refresh();
        }

        search.TextChanged += (_, _) => ApplyFilters();
        categoryFilter.SelectionChanged += (_, _) => ApplyFilters();
        statusFilter.SelectionChanged += (_, _) => ApplyFilters();
        grid.ItemsSource = CollectionViewSource.GetDefaultView(_products);
        void UpdateSelectionActions()
        {
            var selectedCount = grid.SelectedItems.OfType<ProductInfo>().Count();
            editSelectedButton.Visibility = selectedCount == 1 ? Visibility.Visible : Visibility.Collapsed;
            deleteSelectedButton.Visibility = selectedCount > 0 ? Visibility.Visible : Visibility.Collapsed;
            issueStockButton.Visibility = selectedCount == 1 ? Visibility.Visible : Visibility.Collapsed;
            adjustStockButton.Visibility = selectedCount == 1 ? Visibility.Visible : Visibility.Collapsed;
            stocktakeButton.Visibility = selectedCount == 1 ? Visibility.Visible : Visibility.Collapsed;
        }
        grid.SelectionChanged += (_, _) => UpdateSelectionActions();
        UpdateSelectionActions();
        ApplyFilters();
    }

    private async Task DeleteSelectedProductsAsync(IReadOnlyList<ProductInfo> products)
    {
        var apiClient = _apiClient;
        if (apiClient is null
            || MessageBox.Show(
                this,
                $"Delete {products.Count} selected products? This action cannot be undone.",
                "Delete selected products",
                MessageBoxButton.YesNo,
                MessageBoxImage.Warning) != MessageBoxResult.Yes)
        {
            return;
        }

        var deletedCount = 0;
        StockWiseApiException? deleteError = null;
        try
        {
            foreach (var product in products)
            {
                await apiClient.DeleteProductAsync(
                    RequireOrganization().OrganizationId,
                    product.ProductId);
                deletedCount++;
            }
        }
        catch (StockWiseApiException error)
        {
            deleteError = error;
        }

        if (deletedCount > 0)
        {
            try
            {
                await ReloadWorkspaceDataAsync();
            }
            catch (StockWiseApiException error)
            {
                SetWorkspaceStatus(
                    $"Deleted {deletedCount} products, but could not refresh inventory: {error.Message}");
                return;
            }
        }

        if (deleteError is not null)
        {
            SetWorkspaceStatus(
                deletedCount == 0
                    ? deleteError.Message
                    : $"Deleted {deletedCount} of {products.Count} products before the next delete failed: {deleteError.Message}");
            return;
        }

        SetWorkspaceStatus($"{deletedCount} products deleted.");
    }
}
