using System.Collections.ObjectModel;
using System.Globalization;
using System.IO;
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

    private void ExportInventoryCsv()
    {
        var saveDialog = new SaveFileDialog
        {
            FileName = "stockwise-inventory.csv",
            Filter = "CSV files (*.csv)|*.csv"
        };
        if (saveDialog.ShowDialog(this) != true)
        {
            return;
        }
        try
        {
            var lines = new List<string>
            {
                "Product Name,SKU,UPC-A,Category,Description,Price,Variant,Quantity,Reorder Point"
            };
            lines.AddRange(_products.Select(product => string.Join(",",
                Csv(product.ProductName),
                Csv(product.Sku),
                Csv(product.Upc ?? ""),
                Csv(product.CategoryName ?? ""),
                Csv(product.Description ?? ""),
                product.Price.ToString("0.00", CultureInfo.InvariantCulture),
                Csv(product.Variant ?? ""),
                product.Quantity.ToString(CultureInfo.InvariantCulture),
                product.ReorderPoint.ToString(CultureInfo.InvariantCulture))));
            File.WriteAllText(saveDialog.FileName, "\uFEFF" + string.Join(Environment.NewLine, lines));
            SetWorkspaceStatus($"Exported {_products.Count:N0} products.");
        }
        catch (IOException error)
        {
            SetWorkspaceStatus($"Could not export inventory: {error.Message}");
        }
    }

    private static string Csv(string value) => "\"" + value.Replace("\"", "\"\"") + "\"";

    private async Task ShowInventoryHistoryAsync()
    {
        if (_apiClient is null)
        {
            return;
        }
        IReadOnlyList<InventoryMovementInfo> history;
        try
        {
            history = await _apiClient.GetInventoryMovementsAsync(
                RequireOrganization().OrganizationId);
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus($"Could not load inventory history: {error.Message}");
            return;
        }

        var dialog = new Window
        {
            Title = "Stock history",
            Owner = this,
            Width = 940,
            MinWidth = 760,
            MinHeight = 410,
            MaxHeight = 720,
            SizeToContent = SizeToContent.Height,
            WindowStartupLocation = WindowStartupLocation.CenterOwner
        };
        var panel = new DockPanel { Margin = new Thickness(18) };
        var actions = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 12, 0, 0)
        };
        DockPanel.SetDock(actions, Dock.Bottom);
        panel.Children.Add(actions);
        var body = new StackPanel();
        panel.Children.Add(new ScrollViewer
        {
            Content = body,
            MaxHeight = 540,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled
        });
        dialog.Content = panel;

        body.Children.Add(new TextBlock
        {
            Text = "Stock history",
            FontSize = 21,
            FontWeight = FontWeights.SemiBold
        });
        body.Children.Add(new TextBlock
        {
            Text = "Receipts, issues, and stock counts for the selected month or day.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            FontSize = 11,
            Margin = new Thickness(0, 4, 0, 9)
        });
        var monthStarts = Enumerable.Range(0, 120)
            .Select(offset => new DateTime(DateTime.Today.Year, DateTime.Today.Month, 1).AddMonths(-offset))
            .ToList();
        var filters = new WrapPanel { Margin = new Thickness(0, 0, 0, 6) };
        body.Children.Add(filters);
        filters.Children.Add(new TextBlock
        {
            Text = "Month",
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(0, 0, 6, 0)
        });
        var monthPicker = new ComboBox
        {
            Width = 170,
            Margin = new Thickness(0, 0, 12, 0),
            ItemsSource = monthStarts.Select(month => month.ToString("MMMM yyyy", CultureInfo.CurrentCulture)).ToList(),
            SelectedIndex = 0
        };
        filters.Children.Add(monthPicker);
        filters.Children.Add(new TextBlock
        {
            Text = "Day (optional)",
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(0, 0, 6, 0)
        });
        var dayPicker = new WorkspaceDateFilter
        {
            Margin = new Thickness(0, 0, 8, 0)
        };
        dayPicker.DisplayDateStart = DateTime.Today.AddYears(-10);
        dayPicker.DisplayDateEnd = DateTime.Today;
        filters.Children.Add(dayPicker);
        var clearDayButton = new Button
        {
            Content = "Clear day",
            Padding = new Thickness(9, 5, 9, 5),
            Margin = new Thickness(0, 0, 8, 0),
            Visibility = Visibility.Collapsed
        };
        filters.Children.Add(clearDayButton);
        var countText = new TextBlock
        {
            VerticalAlignment = VerticalAlignment.Center,
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 0, 0, 0)
        };
        filters.Children.Add(countText);
        var limitNotice = new TextBlock
        {
            Text = "Showing the latest 200 stock movements. Older activity may not appear in this history view.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 0, 0, 8),
            Visibility = history.Count >= 200 ? Visibility.Visible : Visibility.Collapsed
        };
        body.Children.Add(limitNotice);
        var emptyText = new TextBlock
        {
            Text = history.Count >= 200
                ? "No stock activity for this date range in the latest 200 movements. Older activity may be outside this view."
                : "No stock activity for this date range.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 16, 0, 16),
            Visibility = Visibility.Collapsed
        };
        body.Children.Add(emptyText);
        var grid = CreateDataGrid();
        grid.MinHeight = 160;
        grid.MaxHeight = 340;
        AddColumn(grid, "DATE", "Date", width: new DataGridLength(155));
        AddColumn(grid, "PRODUCT", "Product", width: new DataGridLength(2, DataGridLengthUnitType.Star));
        AddColumn(grid, "ACTIVITY", "Activity", width: new DataGridLength(110));
        AddColumn(grid, "QTY", "Quantity", width: new DataGridLength(130));
        AddColumn(grid, "BY", "Actor", width: new DataGridLength(1, DataGridLengthUnitType.Star));
        AddColumn(grid, "REASON / NOTE", "Reason", width: new DataGridLength(2, DataGridLengthUnitType.Star));
        body.Children.Add(grid);

        DateTime ToLocalTime(string value) =>
            DateTimeOffset.TryParse(value, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal, out var timestamp)
                ? timestamp.LocalDateTime
                : DateTime.MinValue;

        string ActivityLabel(InventoryMovementInfo movement) =>
            movement.TransactionType switch
            {
                "IN" when movement.Remarks?.StartsWith("Adjustment:", StringComparison.OrdinalIgnoreCase) == true => "Adjusted in",
                "IN" => "Received",
                "OUT" when movement.Remarks?.StartsWith("Adjustment:", StringComparison.OrdinalIgnoreCase) == true => "Adjusted out",
                "OUT" => "Issued",
                "STOCKTAKE" => "Stocktake",
                _ => "Other"
            };

        void SetDayPickerRange()
        {
            if (monthPicker.SelectedIndex < 0)
            {
                return;
            }
            var month = monthStarts[monthPicker.SelectedIndex];
            var firstDay = new DateTime(month.Year, month.Month, 1);
            var lastDay = firstDay.AddMonths(1).AddDays(-1);
            dayPicker.DisplayDateStart = firstDay;
            dayPicker.DisplayDateEnd = month.Year == DateTime.Today.Year && month.Month == DateTime.Today.Month
                ? DateTime.Today
                : lastDay;
            var maximumDay = dayPicker.DisplayDateEnd ?? lastDay;
            if (dayPicker.SelectedDate is DateTime selected
                && (selected < firstDay || selected > maximumDay))
            {
                dayPicker.SelectedDate = null;
            }
        }

        void RenderHistory()
        {
            if (monthPicker.SelectedIndex < 0)
            {
                return;
            }
            var month = monthStarts[monthPicker.SelectedIndex];
            var filtered = history
                .Select(movement => (Movement: movement, Date: ToLocalTime(movement.OccurredAt)))
                .Where(item => item.Date != DateTime.MinValue
                    && item.Date.Year == month.Year
                    && item.Date.Month == month.Month
                    && (!dayPicker.SelectedDate.HasValue || item.Date.Date == dayPicker.SelectedDate.Value.Date))
                .ToList();
            countText.Text = $"{filtered.Count:N0} {(filtered.Count == 1 ? "event" : "events")}";
            emptyText.Visibility = filtered.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
            grid.Visibility = filtered.Count == 0 ? Visibility.Collapsed : Visibility.Visible;
            grid.ItemsSource = filtered.Select(item => new
            {
                Date = item.Date.ToString("g", CultureInfo.CurrentCulture),
                Product = $"{item.Movement.ProductName} ({item.Movement.Sku})",
                Activity = ActivityLabel(item.Movement),
                Quantity = item.Movement.TransactionType.Equals("STOCKTAKE", StringComparison.OrdinalIgnoreCase)
                    && item.Movement.CountedQuantity.HasValue
                        ? $"{item.Movement.CountedQuantity.Value:N0} counted"
                            + (item.Movement.ExpectedQuantity.HasValue ? $" · expected {item.Movement.ExpectedQuantity.Value:N0}" : "")
                        : item.Movement.Quantity.ToString("N0", CultureInfo.CurrentCulture),
                Actor = string.IsNullOrWhiteSpace(item.Movement.ActorEmail) ? "Unknown" : item.Movement.ActorEmail,
                Reason = string.IsNullOrWhiteSpace(item.Movement.Remarks) ? "—" : item.Movement.Remarks
            }).ToList();
        }

        monthPicker.SelectionChanged += (_, _) =>
        {
            SetDayPickerRange();
            RenderHistory();
        };
        dayPicker.SelectedDateChanged += (_, _) =>
        {
            clearDayButton.Visibility = dayPicker.SelectedDate.HasValue ? Visibility.Visible : Visibility.Collapsed;
            RenderHistory();
        };
        clearDayButton.Click += (_, _) => dayPicker.SelectedDate = null;
        SetDayPickerRange();
        RenderHistory();
        AddButton(actions, "Close", (_, _) => dialog.Close());
        dialog.ShowDialog();
    }

    private async Task ImportInventoryCsvAsync(IReadOnlyList<CategoryInfo> categories)
    {
        if (_apiClient is null)
        {
            return;
        }
        var dialog = new OpenFileDialog
        {
            Filter = "CSV files (*.csv)|*.csv",
            Title = "Import inventory CSV"
        };
        if (dialog.ShowDialog(this) != true)
        {
            return;
        }
        try
        {
            var rows = ParseCsv(await File.ReadAllTextAsync(dialog.FileName));
            if (rows.Count < 2)
            {
                SetWorkspaceStatus("The CSV must include a header and at least one product row.");
                return;
            }
            if (rows.Count > 501)
            {
                SetWorkspaceStatus("Import is limited to 500 product rows at a time.");
                return;
            }
            var headers = rows[0].Select((value, index) => (Key: value.Trim(), Index: index))
                .ToDictionary(item => item.Key, item => item.Index, StringComparer.OrdinalIgnoreCase);
            var required = new[] { "Product Name", "SKU", "Price", "Quantity", "Reorder Point" };
            if (required.Any(header => !headers.ContainsKey(header)))
            {
                SetWorkspaceStatus("The CSV is missing required columns. Export a StockWise CSV to see the supported format.");
                return;
            }
            string Value(string[] row, string header)
            {
                return headers.TryGetValue(header, out var index) && index < row.Length
                    ? row[index].Trim()
                    : "";
            }
            var entries = new List<(int Row, ProductInfo Product)>();
            var failures = new List<string>();
            for (var index = 1; index < rows.Count; index++)
            {
                var row = rows[index];
                var rowNumber = index + 1;
                var name = Value(row, "Product Name");
                var sku = Value(row, "SKU");
                var priceText = Value(row, "Price");
                var quantityText = Value(row, "Quantity");
                var reorderText = Value(row, "Reorder Point");
                if (name.Length == 0 || sku.Length == 0
                    || !decimal.TryParse(priceText, NumberStyles.Number, CultureInfo.InvariantCulture, out var price)
                    || price < 0
                    || !int.TryParse(quantityText, NumberStyles.None, CultureInfo.InvariantCulture, out var quantity)
                    || quantity < 0
                    || !int.TryParse(reorderText, NumberStyles.None, CultureInfo.InvariantCulture, out var reorderPoint)
                    || reorderPoint < 0)
                {
                    failures.Add($"Row {rowNumber}: invalid product name, SKU, price, or quantity.");
                    continue;
                }
                var categoryName = Value(row, "Category");
                var category = categories.FirstOrDefault(item =>
                    string.Equals(item.CategoryName, categoryName, StringComparison.OrdinalIgnoreCase));
                if (!string.IsNullOrWhiteSpace(categoryName) && category is null)
                {
                    failures.Add($"Row {rowNumber}: category '{categoryName}' does not exist.");
                    continue;
                }
                entries.Add((rowNumber, new ProductInfo
                {
                    ProductName = name,
                    Sku = sku,
                    Upc = string.IsNullOrWhiteSpace(Value(row, "UPC-A")) ? null : Value(row, "UPC-A"),
                    CategoryId = category?.CategoryId,
                    CategoryName = category?.CategoryName,
                    Description = string.IsNullOrWhiteSpace(Value(row, "Description")) ? null : Value(row, "Description"),
                    Price = price,
                    Variant = string.IsNullOrWhiteSpace(Value(row, "Variant")) ? null : Value(row, "Variant"),
                    Quantity = quantity,
                    ReorderPoint = reorderPoint
                }));
            }
            if (entries.Count == 0)
            {
                SetWorkspaceStatus(string.Join(" ", failures));
                return;
            }
            if (MessageBox.Show(
                    this,
                    $"Import {entries.Count} products? Existing products are not updated. {failures.Count} rows are invalid.",
                    "Confirm inventory import",
                    MessageBoxButton.YesNo,
                    MessageBoxImage.Question) != MessageBoxResult.Yes)
            {
                return;
            }

            var imported = 0;
            using var semaphore = new SemaphoreSlim(4);
            var importTasks = entries.Select(async entry =>
            {
                await semaphore.WaitAsync();
                try
                {
                    await _apiClient.CreateProductAsync(RequireOrganization().OrganizationId, entry.Product);
                    Interlocked.Increment(ref imported);
                }
                catch (StockWiseApiException error)
                {
                    lock (failures)
                    {
                        failures.Add($"Row {entry.Row}: {error.Message}");
                    }
                }
                finally
                {
                    semaphore.Release();
                }
            });
            await Task.WhenAll(importTasks);
            await ReloadWorkspaceDataAsync();
            SetWorkspaceStatus($"Imported {imported} products. {failures.Count} row(s) failed.");
            if (failures.Count > 0)
            {
                MessageBox.Show(this, string.Join(Environment.NewLine, failures.Take(20)),
                    "Inventory import results", MessageBoxButton.OK, MessageBoxImage.Information);
            }
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or FormatException or ArgumentException)
        {
            SetWorkspaceStatus($"Could not import inventory: {error.Message}");
        }
    }

    private static List<string[]> ParseCsv(string csv)
    {
        if (csv.StartsWith('\uFEFF'))
        {
            csv = csv[1..];
        }
        var rows = new List<string[]>();
        var row = new List<string>();
        var field = new System.Text.StringBuilder();
        var quoted = false;
        for (var index = 0; index < csv.Length; index++)
        {
            var character = csv[index];
            if (quoted)
            {
                if (character == '"' && index + 1 < csv.Length && csv[index + 1] == '"')
                {
                    field.Append('"');
                    index++;
                }
                else if (character == '"')
                {
                    quoted = false;
                }
                else
                {
                    field.Append(character);
                }
                continue;
            }
            if (character == '"' && field.Length == 0)
            {
                quoted = true;
            }
            else if (character == ',')
            {
                row.Add(field.ToString());
                field.Clear();
            }
            else if (character is '\r' or '\n')
            {
                row.Add(field.ToString());
                field.Clear();
                if (row.Any(value => value.Length > 0))
                {
                    rows.Add(row.ToArray());
                }
                row.Clear();
                if (character == '\r' && index + 1 < csv.Length && csv[index + 1] == '\n')
                {
                    index++;
                }
            }
            else
            {
                field.Append(character);
            }
        }
        if (quoted)
        {
            throw new FormatException("The CSV contains an unclosed quoted field.");
        }
        if (field.Length > 0 || row.Count > 0)
        {
            row.Add(field.ToString());
            rows.Add(row.ToArray());
        }
        return rows;
    }
}
