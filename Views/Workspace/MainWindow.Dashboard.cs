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

    private async Task LoadDashboardPageAsync()
    {
        if (_apiClient is null)
        {
            return;
        }
        try
        {
            var organizationId = RequireOrganization().OrganizationId;
            var flowTask = _apiClient.GetDashboardStockFlowAsync(organizationId, _dashboardDays);
            var ordersTask = _apiClient.GetPurchaseOrdersAsync(organizationId);
            await Task.WhenAll(flowTask, ordersTask);
            BuildDashboardPage(flowTask.Result, ordersTask.Result);
        }
        catch (StockWiseApiException error)
        {
            var root = BeginPage(
                DashboardPage,
                "Dashboard",
                "Inventory and purchase activity at a glance.");
            root.Children.Add(new TextBlock { Text = error.Message, TextWrapping = TextWrapping.Wrap });
        }
    }

    private void BuildDashboardPage(
        DashboardStockFlowInfo flow,
        IReadOnlyList<PurchaseOrderInfo> orders)
    {
        var root = BeginPage(
            DashboardPage,
            "Dashboard",
            "Inventory and purchase activity at a glance.");
        var stats = new UniformGrid { Columns = 3, Margin = new Thickness(0, 0, 0, 14) };
        root.Children.Add(stats);
        AddDashboardCard(stats, "TOTAL STOCK", _products.Sum(item => (long)item.Quantity).ToString("N0"), "Units across inventory");
        AddDashboardCard(stats, "LOW STOCK ITEMS", _products.Count(item =>
            item.Quantity > 0 && item.Quantity <= item.ReorderPoint).ToString("N0"), "At or below reorder point");
        AddDashboardCard(stats, "CRITICAL", _products.Count(item => item.Quantity == 0).ToString("N0"), "Products currently out of stock");

        var panels = new Grid();
        panels.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1.8, GridUnitType.Star) });
        panels.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        root.Children.Add(panels);
        var left = new StackPanel { Margin = new Thickness(0, 0, 8, 0) };
        var leftCard = CreateWorkspaceCard(left);
        Grid.SetColumn(leftCard, 0);
        panels.Children.Add(leftCard);
        var right = new StackPanel { Margin = new Thickness(8, 0, 0, 0) };
        var rightCard = CreateWorkspaceCard(right);
        Grid.SetColumn(rightCard, 1);
        panels.Children.Add(rightCard);

        var recentHeader = new DockPanel { Margin = new Thickness(0, 0, 0, 8) };
        left.Children.Add(recentHeader);
        recentHeader.Children.Add(new TextBlock
        {
            Text = "Recent Inventory",
            FontSize = 16,
            FontWeight = FontWeights.SemiBold,
            VerticalAlignment = VerticalAlignment.Center
        });
        var viewAll = new Button
        {
            Content = "View all",
            Padding = new Thickness(10, 5, 10, 5),
            HorizontalAlignment = HorizontalAlignment.Right
        };
        viewAll.Click += InventoryNavButton_OnClick;
        DockPanel.SetDock(viewAll, Dock.Right);
        recentHeader.Children.Add(viewAll);
        var recentGrid = CreateDataGrid();
        recentGrid.MinHeight = 175;
        AddColumn(recentGrid, "ITEM NAME", nameof(ProductInfo.ProductName));
        AddColumn(recentGrid, "SKU", nameof(ProductInfo.Sku));
        AddColumn(recentGrid, "CATEGORY", nameof(ProductInfo.CategoryDisplay));
        AddColumn(recentGrid, "STOCK", nameof(ProductInfo.Quantity));
        AddColumn(recentGrid, "STATUS", nameof(ProductInfo.StockStatus));
        var recentProducts = flow.RecentProducts
            .Select(item => _products.FirstOrDefault(product => product.ProductId == item.ProductId))
            .Where(item => item is not null)
            .Cast<ProductInfo>()
            .ToList();
        recentGrid.ItemsSource = recentProducts;
        left.Children.Add(recentGrid);
        if (recentProducts.Count == 0)
        {
            left.Children.Add(new TextBlock
            {
                Text = "No stock arrivals have been recorded yet.",
                Foreground = System.Windows.Media.Brushes.LightGray,
                Margin = new Thickness(0, 8, 0, 0)
            });
        }

        var trendHeader = new DockPanel { Margin = new Thickness(0, 0, 0, 8) };
        right.Children.Add(trendHeader);
        trendHeader.Children.Add(new TextBlock
        {
            Text = "Stock Flow Trend",
            FontSize = 17,
            FontWeight = FontWeights.SemiBold,
            VerticalAlignment = VerticalAlignment.Center
        });
        var days = new ComboBox
        {
            ItemsSource = new[] { 7, 14, 30 },
            SelectedItem = _dashboardDays,
            Width = 100,
            HorizontalAlignment = HorizontalAlignment.Right
        };
        DockPanel.SetDock(days, Dock.Right);
        trendHeader.Children.Add(days);
        days.SelectionChanged += async (_, _) =>
        {
            if (days.SelectedItem is int selectedDays && selectedDays != _dashboardDays)
            {
                _dashboardDays = selectedDays;
                await LoadDashboardPageAsync();
            }
        };
        right.Children.Add(new TextBlock
        {
            Text = $"Stock received each day · last {_dashboardDays} days",
            Foreground = System.Windows.Media.Brushes.LightGray,
            FontSize = 11,
            Margin = new Thickness(0, 0, 0, 12)
        });
        var chartPanel = new StackPanel { Margin = new Thickness(0, 0, 0, 8) };
        right.Children.Add(chartPanel);
        var maximumUnits = Math.Max(1, flow.Days.Select(day => day.UnitsReceived).DefaultIfEmpty(0).Max());
        if (flow.Days.Count == 0 || flow.Days.All(day => day.UnitsReceived == 0))
        {
            chartPanel.Children.Add(new TextBlock
            {
                Text = $"No stock was added in the last {_dashboardDays} days.",
                Foreground = System.Windows.Media.Brushes.LightGray,
                Height = 174,
                TextAlignment = TextAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            });
        }
        else
        {
            const double chartWidth = 500;
            const double chartHeight = 205;
            const double leftInset = 34;
            const double rightInset = 30;
            const double topInset = 18;
            const double bottomInset = 50;
            var chart = new Canvas
            {
                Width = chartWidth,
                Height = chartHeight,
                MaxWidth = chartWidth,
                HorizontalAlignment = HorizontalAlignment.Stretch,
                ClipToBounds = true
            };
            for (var step = 0; step < 4; step++)
            {
                var y = topInset + step * 45;
                var axisValue = Math.Round(maximumUnits * (1 - step / 3d));
                var axisLabel = new TextBlock
                {
                    Text = axisValue.ToString("N0"),
                    FontSize = 9,
                    Foreground = System.Windows.Media.Brushes.LightGray,
                    Width = 28,
                    TextAlignment = TextAlignment.Right
                };
                Canvas.SetLeft(axisLabel, 0);
                Canvas.SetTop(axisLabel, y - 6);
                chart.Children.Add(axisLabel);
                var gridLine = new System.Windows.Shapes.Line
                {
                    X1 = leftInset,
                    X2 = chartWidth - rightInset,
                    Y1 = y,
                    Y2 = y,
                    Stroke = new System.Windows.Media.SolidColorBrush(
                        System.Windows.Media.Color.FromArgb(34, 255, 255, 255)),
                    StrokeThickness = 1
                };
                chart.Children.Add(gridLine);
            }
            var points = new System.Windows.Media.PointCollection();
            for (var index = 0; index < flow.Days.Count; index++)
            {
                var x = leftInset
                    + index * (chartWidth - leftInset - rightInset) / Math.Max(flow.Days.Count - 1, 1);
                var y = chartHeight - bottomInset
                    - flow.Days[index].UnitsReceived / (double)maximumUnits
                    * (chartHeight - topInset - bottomInset);
                points.Add(new System.Windows.Point(x, y));
                var point = new System.Windows.Shapes.Ellipse
                {
                    Width = 8,
                    Height = 8,
                    Fill = (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush"),
                    ToolTip = $"{flow.Days[index].Day}: {flow.Days[index].UnitsReceived:N0} units received"
                };
                Canvas.SetLeft(point, x - point.Width / 2);
                Canvas.SetTop(point, y - point.Height / 2);
                chart.Children.Add(point);

                var labelInterval = _dashboardDays == 7 ? 1 : _dashboardDays == 14 ? 2 : 5;
                if (index % labelInterval == 0 || index == flow.Days.Count - 1)
                {
                    var label = DateTime.TryParse(
                        flow.Days[index].Day,
                        CultureInfo.InvariantCulture,
                        DateTimeStyles.AssumeUniversal,
                        out var date)
                        ? (_dashboardDays == 7 ? date.ToString("ddd", CultureInfo.CurrentCulture) : date.ToString("M/d", CultureInfo.CurrentCulture))
                        : flow.Days[index].Day;
                    var dayLabel = new TextBlock
                    {
                        Text = label,
                        FontSize = 9,
                        Foreground = System.Windows.Media.Brushes.LightGray,
                        Width = 42,
                        TextAlignment = TextAlignment.Center
                    };
                    Canvas.SetLeft(dayLabel, x - 21);
                    Canvas.SetTop(dayLabel, chartHeight - 38);
                    chart.Children.Add(dayLabel);
                }
            }
            var trendLine = new System.Windows.Shapes.Polyline
            {
                Points = points,
                Stroke = (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush"),
                StrokeThickness = 2,
                StrokeLineJoin = System.Windows.Media.PenLineJoin.Round
            };
            chart.Children.Insert(4, trendLine);
            chartPanel.Children.Add(new Viewbox
            {
                Stretch = System.Windows.Media.Stretch.Uniform,
                HorizontalAlignment = HorizontalAlignment.Stretch,
                Child = chart
            });
        }

        right.Children.Add(new TextBlock
        {
            Text = "Incoming stock and orders",
            FontSize = 14,
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 12, 0, 6)
        });
        var alertRows = new StackPanel();
        var alertCutoff = DateTime.UtcNow.Date.AddDays(-_dashboardDays);
        var alerts = flow.RecentReceipts
            .Select(receipt => DateTime.TryParse(
                    receipt.ReceivedAt,
                    CultureInfo.InvariantCulture,
                    DateTimeStyles.AssumeUniversal,
                    out var receivedAt)
                ? (Timestamp: receivedAt.ToUniversalTime(), Title: receipt.ProductName,
                    Detail: $"{receipt.Quantity:N0} { (receipt.Quantity == 1 ? "unit" : "units")} added · {receivedAt.ToLocalTime():g}",
                    Tag: "Received")
                : (Timestamp: DateTime.MinValue, Title: "", Detail: "", Tag: ""))
            .Where(alert => alert.Timestamp >= alertCutoff)
            .Concat(orders.Select(order => DateTime.TryParse(
                    order.CreatedAt,
                    CultureInfo.InvariantCulture,
                    DateTimeStyles.AssumeUniversal,
                    out var createdAt)
                ? (Timestamp: createdAt.ToUniversalTime(), Title: $"Purchase order #{order.OrderNumber}",
                    Detail: $"{order.Items.Count:N0} {(order.Items.Count == 1 ? "item" : "items")} · {order.Items.Sum(item => item.QuantityOrdered):N0} units ordered · {createdAt.ToLocalTime():g}",
                    Tag: order.Status)
                : (Timestamp: DateTime.MinValue, Title: "", Detail: "", Tag: ""))
                .Where(alert => alert.Timestamp >= alertCutoff))
            .OrderByDescending(alert => alert.Timestamp)
            .ToList();
        var alertHeader = new DockPanel { Margin = new Thickness(0, 10, 0, 0) };
        alertHeader.Children.Add(new TextBlock
        {
            Text = "URGENT ALERTS",
            FontSize = 9,
            FontWeight = FontWeights.SemiBold,
            Foreground = System.Windows.Media.Brushes.LightGray,
            VerticalAlignment = VerticalAlignment.Center
        });
        var alertCount = new TextBlock
        {
            Text = alerts.Count.ToString(CultureInfo.CurrentCulture),
            FontSize = 10,
            Foreground = System.Windows.Media.Brushes.LightGray,
            HorizontalAlignment = HorizontalAlignment.Right
        };
        DockPanel.SetDock(alertCount, Dock.Right);
        alertHeader.Children.Add(alertCount);
        right.Children.Add(new Border
        {
            BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
            BorderThickness = new Thickness(0, 1, 0, 0),
            Padding = new Thickness(0, 10, 0, 0),
            Child = alertHeader
        });
        var alertScroll = new ScrollViewer
        {
            MaxHeight = 196,
            MinHeight = 44,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
            CanContentScroll = true,
            Margin = new Thickness(0, 8, 0, 0)
        };
        if (alerts.Count == 0)
        {
            alertRows.Children.Add(new TextBlock
            {
                Text = $"No stock arrivals or purchase orders in the last {_dashboardDays} days.",
                Foreground = System.Windows.Media.Brushes.LightGray,
                TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 4, 0, 8)
            });
        }
        foreach (var alert in alerts)
        {
            var alertRow = new Grid { Margin = new Thickness(0, 5, 0, 5) };
            alertRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            alertRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            var alertDetails = new StackPanel();
            alertDetails.Children.Add(new TextBlock
            {
                Text = alert.Title,
                FontWeight = FontWeights.SemiBold,
                TextTrimming = TextTrimming.CharacterEllipsis
            });
            alertDetails.Children.Add(new TextBlock
            {
                Text = alert.Detail,
                Foreground = System.Windows.Media.Brushes.LightGray,
                FontSize = 10,
                TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 3, 8, 0)
            });
            alertRow.Children.Add(alertDetails);
            var tag = new Border
            {
                BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
                BorderThickness = new Thickness(1),
                Padding = new Thickness(6, 3, 6, 3),
                VerticalAlignment = VerticalAlignment.Center,
                Child = new TextBlock { Text = alert.Tag, FontSize = 9 }
            };
            Grid.SetColumn(tag, 1);
            alertRow.Children.Add(tag);
            alertRows.Children.Add(new Border
            {
                Background = new System.Windows.Media.SolidColorBrush(
                    System.Windows.Media.Color.FromArgb(22, 224, 122, 46)),
                BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush"),
                BorderThickness = new Thickness(2, 0, 0, 0),
                Padding = new Thickness(7, 6, 7, 6),
                Child = alertRow
            });
        }
        alertScroll.Content = alertRows;
        right.Children.Add(alertScroll);
        var inventoryLink = new Button
        {
            Content = "View inventory",
            Foreground = (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush"),
            Background = System.Windows.Media.Brushes.Transparent,
            BorderThickness = new Thickness(0),
            Padding = new Thickness(0),
            Margin = new Thickness(0, 8, 0, 0),
            HorizontalAlignment = HorizontalAlignment.Left,
            FontSize = 10
        };
        inventoryLink.Click += InventoryNavButton_OnClick;
        right.Children.Add(inventoryLink);
        var ordersLink = new Button
        {
            Content = "View orders",
            Foreground = (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush"),
            Background = System.Windows.Media.Brushes.Transparent,
            BorderThickness = new Thickness(0),
            Padding = new Thickness(0),
            Margin = new Thickness(0, 3, 0, 0),
            HorizontalAlignment = HorizontalAlignment.Left,
            FontSize = 10
        };
        ordersLink.Click += OrdersNavButton_OnClick;
        right.Children.Add(ordersLink);

        var attentionPanel = new StackPanel();
        var attentionHeader = new DockPanel { Margin = new Thickness(0, 0, 0, 10) };
        attentionPanel.Children.Add(attentionHeader);
        attentionHeader.Children.Add(new StackPanel
        {
            Children =
            {
                new TextBlock { Text = "Needs attention", FontSize = 16, FontWeight = FontWeights.SemiBold },
                new TextBlock
                {
                    Text = "Products at or below their reorder point.",
                    Foreground = System.Windows.Media.Brushes.LightGray,
                    FontSize = 11,
                    Margin = new Thickness(0, 3, 0, 0)
                }
            }
        });
        var attentionViewAll = new Button
        {
            Content = "View inventory",
            Padding = new Thickness(10, 5, 10, 5),
            HorizontalAlignment = HorizontalAlignment.Right
        };
        attentionViewAll.Click += InventoryNavButton_OnClick;
        DockPanel.SetDock(attentionViewAll, Dock.Right);
        attentionHeader.Children.Add(attentionViewAll);
        var attentionItems = _products
            .Where(product => product.Quantity <= product.ReorderPoint)
            .OrderBy(product => product.Quantity == 0 ? 0 : 1)
            .ThenBy(product => product.Quantity)
            .Take(5)
            .ToList();
        if (attentionItems.Count == 0)
        {
            attentionPanel.Children.Add(new TextBlock
            {
                Text = "No products need attention.",
                Foreground = System.Windows.Media.Brushes.LightGray,
                Margin = new Thickness(0, 4, 0, 4)
            });
        }
        foreach (var product in attentionItems)
        {
            var row = new Grid { Margin = new Thickness(0, 6, 0, 6) };
            row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(140) });
            row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(110) });
            var productDetails = new StackPanel();
            productDetails.Children.Add(new TextBlock
            {
                Text = product.ProductName,
                FontWeight = FontWeights.SemiBold,
                TextTrimming = TextTrimming.CharacterEllipsis
            });
            productDetails.Children.Add(new TextBlock
            {
                Text = product.Sku,
                Foreground = System.Windows.Media.Brushes.LightGray,
                FontSize = 10,
                Margin = new Thickness(0, 2, 0, 0)
            });
            row.Children.Add(productDetails);
            var stock = new TextBlock
            {
                Text = $"{product.Quantity:N0} of {product.ReorderPoint:N0} reorder point",
                VerticalAlignment = VerticalAlignment.Center,
                HorizontalAlignment = HorizontalAlignment.Center
            };
            Grid.SetColumn(stock, 1);
            row.Children.Add(stock);
            var status = new TextBlock
            {
                Text = product.Quantity == 0 ? "Out of stock" : "Low stock",
                Foreground = product.Quantity == 0
                    ? System.Windows.Media.Brushes.OrangeRed
                    : (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush"),
                VerticalAlignment = VerticalAlignment.Center,
                HorizontalAlignment = HorizontalAlignment.Right
            };
            Grid.SetColumn(status, 2);
            row.Children.Add(status);
            attentionPanel.Children.Add(row);
        }
        root.Children.Add(CreateWorkspaceCard(attentionPanel, new Thickness(0, 12, 0, 0)));

        var footer = new UniformGrid { Columns = 4, Margin = new Thickness(0, 16, 0, 0) };
        root.Children.Add(footer);
        AddDashboardCard(footer, "PRODUCTS TRACKED", _products.Count.ToString("N0"), "Current inventory", blackBackground: true);
        AddDashboardCard(footer, "ORDERS TRACKED", orders.Count.ToString("N0"), "Active purchase orders", blackBackground: true);
        var updatedAt = _products
            .Select(product => DateTime.TryParse(product.UpdatedAt, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal, out var productUpdatedAt) ? productUpdatedAt : DateTime.MinValue)
            .DefaultIfEmpty(DateTime.MinValue)
            .Max();
        AddDashboardCard(footer, "LAST INVENTORY UPDATE", updatedAt == DateTime.MinValue ? "No stock updates" : FormatRelativeTime(DateTime.UtcNow - updatedAt.ToUniversalTime()), "Most recent inventory change", blackBackground: true);
        var orderValue = orders.Sum(order => order.Items.Sum(item => item.QuantityOrdered * item.UnitPrice));
        AddDashboardCard(footer, "PURCHASE ORDER VALUE", orderValue.ToString("C2"), "Open and received orders", blackBackground: true);
    }

    private static void AddDashboardCard(
        Panel panel,
        string title,
        string value,
        string note,
        bool blackBackground = false)
    {
        var border = new Border
        {
            Background = (System.Windows.Media.Brush)Application.Current.FindResource(
                blackBackground ? "MetricCardBrush" : "SurfaceBrush"),
            BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
            BorderThickness = new Thickness(1),
            Padding = new Thickness(14, 12, 14, 12),
            Margin = new Thickness(0, 0, 8, 8),
            MinHeight = 88,
            VerticalAlignment = VerticalAlignment.Top
        };
        var content = new StackPanel();
        content.Children.Add(new TextBlock { Text = title, FontSize = 9, Foreground = System.Windows.Media.Brushes.LightGray, FontWeight = FontWeights.SemiBold });
        content.Children.Add(new TextBlock { Text = value, FontSize = 23, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 4, 0, 1) });
        content.Children.Add(new TextBlock { Text = note, FontSize = 10, Foreground = System.Windows.Media.Brushes.LightGray, TextWrapping = TextWrapping.Wrap });
        border.Child = content;
        panel.Children.Add(border);
    }

    private static Border CreateWorkspaceCard(UIElement content, Thickness? margin = null)
    {
        return new Border
        {
            Background = (System.Windows.Media.Brush)Application.Current.FindResource("SurfaceBrush"),
            BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
            BorderThickness = new Thickness(1),
            Padding = new Thickness(14),
            Margin = margin ?? new Thickness(0),
            Child = content
        };
    }

    private void UpdateDashboardMetrics()
    {
        UnitsMetric.Text = _products.Sum(product => (long)product.Quantity).ToString("N0");
        LowStockMetric.Text = _products.Count(product =>
            product.Quantity > 0 && product.Quantity <= product.ReorderPoint).ToString("N0");
        CriticalMetric.Text = _products.Count(product => product.Quantity == 0).ToString("N0");
        if (_activeOrganization is not null)
        {
            InventoryCountText.Text = $"{_products.Count:N0} products in {_activeOrganization.OrganizationName}";
        }
    }
}
