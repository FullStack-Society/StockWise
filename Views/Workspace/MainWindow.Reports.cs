using System.Collections.ObjectModel;
using System.Globalization;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Data;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using Microsoft.Win32;
using StockWise.Desktop.Models;
using StockWise.Desktop.Services;

namespace StockWise.Desktop;

public partial class MainWindow
{

    private async Task LoadReportsPageAsync(int days = 365)
    {
        var organization = RequireOrganization();
        if (!organization.Role.Equals("owner", StringComparison.OrdinalIgnoreCase)
            && !organization.Role.Equals("manager", StringComparison.OrdinalIgnoreCase))
        {
            var root = BeginPage(ReportsPage, "Reports & Analytics", "Inventory value and stock movement.");
            root.Children.Add(new TextBlock
            {
                Text = "Reports are for Owners and Managers. Ask your organization owner to change your role if you need access.",
                TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 12, 0, 0)
            });
            return;
        }
        if (_apiClient is null)
        {
            return;
        }
        try
        {
            _currentReport = await _apiClient.GetInventoryReportAsync(organization.OrganizationId, days);

            var auxiliaryErrors = new List<string>();
            try
            {
                var orders = await _apiClient.GetPurchaseOrdersAsync(organization.OrganizationId);
                _reportPurchaseOrderValue = orders.Sum(order =>
                    order.Items.Sum(item => item.QuantityOrdered * item.UnitPrice));
            }
            catch (StockWiseApiException error)
            {
                _reportPurchaseOrderValue = 0;
                auxiliaryErrors.Add($"Purchase order totals unavailable: {error.Message}");
            }

            try
            {
                _reportCategories = await _apiClient.GetCategoriesAsync(organization.OrganizationId);
            }
            catch (StockWiseApiException error)
            {
                _reportCategories = [];
                auxiliaryErrors.Add($"Category breakdown unavailable: {error.Message}");
            }

            try
            {
                var consent = await _apiClient.GetUsageAnalyticsConsentAsync();
                _usageAnalyticsConsented = consent.Enabled;
                if (consent.Enabled)
                {
                    _usageAnalyticsSummary = await _apiClient.GetUsageAnalyticsSummaryAsync(
                        organization.OrganizationId, 30);
                    _usageAnalyticsError = null;
                }
                else
                {
                    _usageAnalyticsSummary = null;
                    _usageAnalyticsError = null;
                }
            }
            catch (StockWiseApiException error)
            {
                _usageAnalyticsConsented = false;
                _usageAnalyticsSummary = null;
                _usageAnalyticsError = error.Message;
                auxiliaryErrors.Add($"Anonymous usage analytics unavailable: {error.Message}");
            }
            BuildReportsPage(days);
            if (auxiliaryErrors.Count > 0)
            {
                SetWorkspaceStatus(string.Join(" · ", auxiliaryErrors));
            }
        }
        catch (StockWiseApiException error)
        {
            var root = BeginPage(ReportsPage, "Reports & Analytics", "Sales, inventory value, and stock movement.");
            root.Children.Add(new TextBlock { Text = error.Message, TextWrapping = TextWrapping.Wrap });
        }
    }

    private void BuildReportsPage(int days)
    {
        if (_currentReport is null)
        {
            return;
        }
        var report = _currentReport;
        var root = BeginPage(
            ReportsPage,
            "Reports & Analytics",
            "Inventory value, stock levels, sales, and stock movement.");
        var toolbar = new WrapPanel();
        root.Children.Add(toolbar);
        var period = new ComboBox
        {
            ItemsSource = new[] { 30, 90, 365 },
            SelectedItem = days,
            Width = 120,
            Height = 32,
            Margin = new Thickness(0, 0, 8, 8)
        };
        toolbar.Children.Add(period);
        period.SelectionChanged += async (_, _) =>
            await LoadReportsPageAsync(period.SelectedItem is int selected ? selected : 365);
        AddButton(toolbar, "Print report", (_, _) =>
        {
            var printDialog = new PrintDialog();
            if (printDialog.ShowDialog() == true)
            {
                printDialog.PrintVisual(ReportsPage, "StockWise report");
            }
        });
        AddButton(toolbar, "Export CSV", (_, _) => ExportReportCsv(report, days));
        var stats = new UniformGrid { Columns = 3, Margin = new Thickness(0, 4, 0, 10) };
        root.Children.Add(stats);
        AddDashboardCard(stats, "INVENTORY SELLING VALUE", report.InventoryValue.ToString("C2"), "On-hand units × selling price");
        AddDashboardCard(stats, "PURCHASE ORDER VALUE", _reportPurchaseOrderValue.ToString("C2"), "Across all recorded orders");
        AddDashboardCard(stats, "UNITS IN STOCK", report.StockUnits.ToString("N0"), $"{report.ProductCount:N0} active products");
        AddDashboardCard(
            stats,
            "RECORDED SALES REVENUE",
            report.SalesRevenue.ToString("C2"),
            $"Earlier sales aren’t included · tracking since {FormatReportDate(report.SalesRevenueTrackingSince)}");
        AddDashboardCard(
            stats,
            "SALES",
            report.SalesCount.ToString("N0"),
            $"{report.UnitsSold:N0} units sold · {FormatComparison(report.SalesCount, report.PreviousSalesCount)}");
        AddDashboardCard(
            stats,
            "LOW / CRITICAL",
            (report.LowStockCount + report.CriticalCount).ToString("N0"),
            $"{report.LowStockCount:N0} low · {report.CriticalCount:N0} critical");
        var activity = new TextBlock
        {
            Text = $"Last {days} days — {report.UnitsReceived:N0} units received, {report.UnitsIssued:N0} issued, {report.UnitsSold:N0} sold.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 0, 0, 10)
        };
        root.Children.Add(CreateWorkspaceCard(activity));
        var reportPanels = new Grid { Margin = new Thickness(0, 10, 0, 14) };
        reportPanels.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1.6, GridUnitType.Star) });
        reportPanels.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        root.Children.Add(reportPanels);

        var movement = new StackPanel();
        var movementCard = CreateWorkspaceCard(movement);
        Grid.SetColumn(movementCard, 0);
        reportPanels.Children.Add(movementCard);
        movement.Children.Add(new TextBlock
        {
            Text = "Stock Movement",
            FontSize = 15,
            FontWeight = FontWeights.SemiBold
        });
        var movementSubtitle = new TextBlock
        {
            Text = $"Daily units received and issued, with estimated selling value · {_accountSettings?.Timezone ?? TimeZoneInfo.Local.Id}",
            FontSize = 10,
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 3, 0, 6)
        };
        movement.Children.Add(movementSubtitle);
        var movementLegend = new WrapPanel { Margin = new Thickness(0, 0, 0, 2) };
        foreach (var (label, color) in new[]
        {
            ("Received · units", System.Windows.Media.Brushes.LightGray),
            ("Issued · units", System.Windows.Media.Brushes.LightGray),
            ($"Received selling value · {_accountSettings?.Currency ?? "USD"}", System.Windows.Media.Brushes.Tan)
        })
        {
            var legendItem = new StackPanel
            {
                Orientation = Orientation.Horizontal,
                Margin = new Thickness(0, 0, 12, 4)
            };
            legendItem.Children.Add(new Border
            {
                Width = 18,
                Height = 3,
                Background = color,
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 0, 5, 0)
            });
            if (label.StartsWith("Issued", StringComparison.Ordinal))
            {
                var indicator = (Border)legendItem.Children[0];
                indicator.Background = System.Windows.Media.Brushes.Transparent;
                indicator.BorderBrush = System.Windows.Media.Brushes.LightGray;
                indicator.BorderThickness = new Thickness(0, 1, 0, 0);
            }
            legendItem.Children.Add(new TextBlock
            {
                Text = label,
                FontSize = 9,
                Foreground = System.Windows.Media.Brushes.LightGray
            });
            movementLegend.Children.Add(legendItem);
        }
        var movementControls = new WrapPanel { Margin = new Thickness(0, 8, 0, 4) };
        movement.Children.Add(movementControls);
        movement.Children.Add(movementLegend);
        var groupBy = "Day";
        var zoom = 1d;
        var chartHost = new StackPanel();
        movement.Children.Add(chartHost);
        var groupButtons = new Dictionary<string, Button>(StringComparer.Ordinal);
        void UpdateMovementGroupButtons()
        {
            foreach (var (option, button) in groupButtons)
            {
                var isSelected = option == groupBy;
                button.BorderBrush = isSelected
                    ? (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush")
                    : (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush");
                button.Foreground = isSelected
                    ? (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush")
                    : System.Windows.Media.Brushes.LightGray;
                button.Background = isSelected
                    ? (System.Windows.Media.Brush)Application.Current.FindResource("AccentSoftBrush")
                    : System.Windows.Media.Brushes.Transparent;
            }
        }
        var zoomLabel = new TextBlock
        {
            Text = "100%",
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(4, 0, 0, 6)
        };
        foreach (var option in new[] { "Day", "Week", "Month", "Year" })
        {
            var button = new Button
            {
                Content = option,
                MinHeight = 26,
                Padding = new Thickness(9, 3, 9, 3),
                Margin = new Thickness(0, 0, 5, 6),
                Background = System.Windows.Media.Brushes.Transparent,
                BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush")
            };
            groupButtons.Add(option, button);
            movementControls.Children.Add(button);
            button.Click += (_, _) =>
            {
                groupBy = option;
                movementSubtitle.Text = $"{option} units received and issued, with estimated selling value · {_accountSettings?.Timezone ?? TimeZoneInfo.Local.Id}";
                UpdateMovementGroupButtons();
                RenderMovementChart();
            };
        }
        UpdateMovementGroupButtons();
        var zoomOutButton = new Button
        {
            Content = "+",
            ToolTip = "Zoom out to show higher values",
            MinWidth = 32,
            MinHeight = 30,
            Padding = new Thickness(0),
            Margin = new Thickness(0, 0, 4, 6)
        };
        var zoomInButton = new Button
        {
            Content = "−",
            ToolTip = "Zoom in vertically",
            MinWidth = 32,
            MinHeight = 30,
            Padding = new Thickness(0),
            Margin = new Thickness(0, 0, 4, 6)
        };
        var resetZoomButton = new Button
        {
            Content = "↻",
            ToolTip = "Reset zoom",
            MinWidth = 32,
            MinHeight = 30,
            Padding = new Thickness(0),
            Margin = new Thickness(0, 0, 4, 6)
        };
        movementControls.Children.Add(zoomOutButton);
        movementControls.Children.Add(zoomInButton);
        movementControls.Children.Add(resetZoomButton);
        movementControls.Children.Add(zoomLabel);

        void RenderMovementChart()
        {
            chartHost.Children.Clear();
            zoomLabel.Text = $"{zoom * 100:0}%";
            var points = GetReportMovementPoints(report, groupBy);
            movementSubtitle.Text = $"{groupBy} units received and issued, with estimated selling value · {_accountSettings?.Timezone ?? TimeZoneInfo.Local.Id}";
            if (points.Count == 0)
            {
                chartHost.Children.Add(new TextBlock
                {
                    Text = "No stock movements were recorded in this period.",
                    Foreground = System.Windows.Media.Brushes.LightGray,
                    Margin = new Thickness(0, 16, 0, 24)
                });
                return;
            }

            var chartWidth = Math.Min(8192d, Math.Max(1000d, 112d + Math.Max(0, points.Count - 1) * 48d));
            const double chartHeight = 250;
            const double left = 24;
            const double rightPadding = 24;
            const double top = 28;
            const double bottom = 202;
            var plotWidth = chartWidth - left - rightPadding;
            var plotHeight = bottom - top;
            var unitsMaximum = Math.Max(1, points.Max(point =>
                Math.Max(point.UnitsReceived, point.UnitsIssued))) * (decimal)zoom;
            var valueMaximum = Math.Max(1m, points.Max(point => point.ReceivedValue)) * (decimal)zoom;
            var canvas = new Canvas
            {
                Width = chartWidth,
                Height = chartHeight,
                Background = System.Windows.Media.Brushes.Transparent
            };
            var leftAxis = new Canvas { Width = 48, Height = chartHeight };
            var rightAxis = new Canvas { Width = 68, Height = chartHeight };
            for (var step = 0; step <= 3; step++)
            {
                var y = top + plotHeight * step / 3;
                canvas.Children.Add(new Line
                {
                    X1 = 0,
                    X2 = chartWidth,
                    Y1 = y,
                    Y2 = y,
                    Stroke = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
                    StrokeThickness = 1
                });
                var axisValue = unitsMaximum * (3 - step) / 3;
                var axisLabel = new TextBlock
                {
                    Text = axisValue.ToString("N0"),
                    FontSize = 9,
                    Foreground = System.Windows.Media.Brushes.LightGray
                };
                Canvas.SetLeft(axisLabel, 0);
                Canvas.SetTop(axisLabel, y - 7);
                leftAxis.Children.Add(axisLabel);
                var valueAxisLabel = new TextBlock
                {
                    Text = FormatCompactCurrency(valueMaximum * (3 - step) / 3),
                    FontSize = 9,
                    Foreground = System.Windows.Media.Brushes.LightGray
                };
                Canvas.SetLeft(valueAxisLabel, 4);
                Canvas.SetTop(valueAxisLabel, y - 7);
                rightAxis.Children.Add(valueAxisLabel);
            }

            Point GetPoint(int index, decimal value, decimal maximum)
            {
                var x = points.Count == 1
                    ? left + plotWidth / 2
                    : left + plotWidth * index / (points.Count - 1);
                var y = bottom - (double)(value / maximum) * plotHeight;
                return new Point(x, y);
            }

            void AddSeries(Func<ReportMovementPoint, decimal> valueSelector, decimal maximum, System.Windows.Media.Brush brush, bool dashed = false)
            {
                if (points.Count == 0)
                {
                    return;
                }

                var line = new Polyline
                {
                    Stroke = brush,
                    StrokeThickness = 2,
                    StrokeDashArray = dashed ? new System.Windows.Media.DoubleCollection { 1, 3 } : null,
                    Points = new System.Windows.Media.PointCollection(points
                        .Select((point, index) => GetPoint(index, valueSelector(point), maximum)))
                };
                canvas.Children.Add(line);
                for (var index = 0; index < points.Count; index++)
                {
                    var point = points[index];
                    var marker = new Ellipse
                    {
                        Width = 5,
                        Height = 5,
                        Fill = brush,
                        ToolTip = $"{point.Label}: {point.UnitsReceived:N0} received · {point.UnitsIssued:N0} issued · {point.ReceivedValue.ToString("C2", CultureInfo.CurrentCulture)} received value"
                    };
                    var position = GetPoint(index, valueSelector(point), maximum);
                    Canvas.SetLeft(marker, position.X - 2.5);
                    Canvas.SetTop(marker, position.Y - 2.5);
                    canvas.Children.Add(marker);
                }
            }

            AddSeries(point => point.UnitsReceived, unitsMaximum, System.Windows.Media.Brushes.Orange);
            AddSeries(point => point.UnitsIssued, unitsMaximum, System.Windows.Media.Brushes.LightGray, dashed: true);
            AddSeries(point => point.ReceivedValue, valueMaximum, System.Windows.Media.Brushes.Tan);
            var labelStep = Math.Max(1, (int)Math.Ceiling(points.Count / 10d));
            for (var index = 0; index < points.Count; index++)
            {
                if (index % labelStep != 0 && index != points.Count - 1)
                {
                    continue;
                }
                var label = new TextBlock
                {
                    Text = points[index].Label,
                    FontSize = 9,
                    Foreground = System.Windows.Media.Brushes.LightGray
                };
                var position = GetPoint(index, 0, 1);
                Canvas.SetLeft(label, position.X - 20);
                Canvas.SetTop(label, bottom + 8);
                canvas.Children.Add(label);
            }

            var chartScroller = new ScrollViewer
            {
                Content = canvas,
                Height = chartHeight,
                HorizontalScrollBarVisibility = ScrollBarVisibility.Auto,
                VerticalScrollBarVisibility = ScrollBarVisibility.Disabled
            };
            chartScroller.Loaded += (_, _) => chartScroller.Dispatcher.BeginInvoke(
                System.Windows.Threading.DispatcherPriority.Loaded,
                new Action(() =>
                {
                    chartScroller.UpdateLayout();
                    chartScroller.ScrollToEnd();
                    AutoHideScrollBars.KeepVisible(chartScroller, Orientation.Horizontal);
                }));
            var chartFrame = new Grid { Height = chartHeight };
            chartFrame.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(48) });
            chartFrame.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            chartFrame.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(68) });
            chartFrame.Children.Add(leftAxis);
            Grid.SetColumn(chartScroller, 1);
            chartFrame.Children.Add(chartScroller);
            Grid.SetColumn(rightAxis, 2);
            chartFrame.Children.Add(rightAxis);
            chartHost.Children.Add(chartFrame);

            var hoverDate = new TextBlock { FontWeight = FontWeights.SemiBold };
            var hoverReceived = new TextBlock();
            var hoverIssued = new TextBlock();
            var hoverValue = new TextBlock();
            var hoverDetails = new Border
            {
                BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
                BorderThickness = new Thickness(0),
                Padding = new Thickness(10, 8, 10, 8),
                Margin = new Thickness(0, 8, 0, 0),
                Height = 42,
                Opacity = 0,
                IsHitTestVisible = false
            };
            var detailLayout = new WrapPanel();
            foreach (var detail in new[] { hoverDate, hoverReceived, hoverIssued, hoverValue })
            {
                detail.Margin = new Thickness(0, 0, 16, 0);
                detailLayout.Children.Add(detail);
            }
            hoverDetails.Child = detailLayout;
            chartHost.Children.Add(hoverDetails);
            canvas.MouseMove += (_, args) =>
            {
                var position = args.GetPosition(canvas);
                var ratio = (position.X - left) / plotWidth;
                var index = Math.Clamp(
                    (int)Math.Round(ratio * (points.Count - 1)),
                    0,
                    points.Count - 1);
                var point = points[index];
                var dateFormat = _accountSettings?.DateFormat switch
                {
                    "dmy" => "dd/MM/yyyy",
                    "ymd" => "yyyy/MM/dd",
                    _ => "MM/dd/yyyy"
                };
                hoverDate.Text = groupBy switch
                {
                    "Week" => $"Week of {point.Date.ToString(dateFormat, CultureInfo.CurrentCulture)}",
                    "Month" => point.Date.ToString("MMMM yyyy", CultureInfo.CurrentCulture),
                    "Year" => point.Date.ToString("yyyy", CultureInfo.InvariantCulture),
                    _ => point.Date.ToString(dateFormat, CultureInfo.CurrentCulture)
                };
                hoverReceived.Text = $"Received: {point.UnitsReceived:N0} units";
                hoverIssued.Text = $"Issued: {point.UnitsIssued:N0} units";
                hoverValue.Text = $"Estimated selling value: {point.ReceivedValue.ToString("C2", CultureInfo.CurrentCulture)}";
                hoverDetails.BorderThickness = new Thickness(1);
                hoverDetails.Opacity = 1;
            };
            canvas.MouseLeave += (_, _) =>
            {
                hoverDetails.BorderThickness = new Thickness(0);
                hoverDetails.Opacity = 0;
            };
        }

        zoomOutButton.Click += (_, _) =>
        {
            zoom = Math.Min(zoom * 1.25, 3.8);
            RenderMovementChart();
        };
        zoomInButton.Click += (_, _) =>
        {
            zoom = Math.Max(zoom / 1.25, 1);
            RenderMovementChart();
        };
        resetZoomButton.Click += (_, _) =>
        {
            zoom = 1;
            RenderMovementChart();
        };
        RenderMovementChart();

        var categoryNames = _reportCategories
            .Select(category => category.CategoryName)
            .Concat(report.Products.Select(product =>
                string.IsNullOrWhiteSpace(product.Category) ? "Uncategorized" : product.Category))
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToList();
        var categoryValues = categoryNames.ToDictionary(
            name => name, _ => 0m, StringComparer.OrdinalIgnoreCase);
        var categoryUnits = categoryNames.ToDictionary(
            name => name, _ => 0L, StringComparer.OrdinalIgnoreCase);
        foreach (var product in report.Products)
        {
            var category = string.IsNullOrWhiteSpace(product.Category)
                ? "Uncategorized"
                : product.Category;
            categoryValues[category] += product.Price * product.Quantity;
            categoryUnits[category] += product.Quantity;
        }
        var categories = categoryValues
            .Select(group => new
            {
                Name = group.Key,
                Value = group.Value,
                Units = categoryUnits[group.Key]
            })
            .OrderBy(group => group.Name, StringComparer.CurrentCultureIgnoreCase)
            .ToList();
        var useCategoryUnits = categories.Sum(item => item.Value) == 0;
        var totalCategoryValue = useCategoryUnits
            ? categories.Sum(item => (decimal)item.Units)
            : categories.Sum(item => item.Value);
        var categoryColors = new[]
        {
            System.Windows.Media.Color.FromRgb(233, 149, 64),
            System.Windows.Media.Color.FromRgb(63, 185, 122),
            System.Windows.Media.Color.FromRgb(101, 167, 220),
            System.Windows.Media.Color.FromRgb(187, 131, 218),
            System.Windows.Media.Color.FromRgb(220, 110, 110),
            System.Windows.Media.Color.FromRgb(214, 189, 83)
        };
        var categoryPanel = new Grid { Margin = new Thickness(8, 0, 0, 0) };
        categoryPanel.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        categoryPanel.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        categoryPanel.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        categoryPanel.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
        var categoryCard = CreateWorkspaceCard(categoryPanel);
        Grid.SetColumn(categoryCard, 1);
        reportPanels.Children.Add(categoryCard);
        var categoryTitle = new TextBlock
        {
            Text = "Inventory by Category",
            FontSize = 15,
            FontWeight = FontWeights.SemiBold
        };
        categoryPanel.Children.Add(categoryTitle);
        var categorySubtitle = new TextBlock
        {
            Text = useCategoryUnits ? "Share by units in stock" : "Share by current inventory value",
            FontSize = 10,
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 3, 0, 6)
        };
        Grid.SetRow(categorySubtitle, 1);
        categoryPanel.Children.Add(categorySubtitle);
        if (categories.Count == 0)
        {
            var emptyCategoryText = new TextBlock
            {
                Text = "No active inventory to summarize.",
                Foreground = System.Windows.Media.Brushes.LightGray,
                Height = 74,
                VerticalAlignment = VerticalAlignment.Center
            };
            Grid.SetRow(emptyCategoryText, 2);
            categoryPanel.Children.Add(emptyCategoryText);
        }
        else
        {
            var donut = new Canvas { Width = 210, Height = 210 };
            const double center = 105;
            const double radius = 82;
            var track = new Ellipse
            {
                Width = radius * 2,
                Height = radius * 2,
                Stroke = new System.Windows.Media.SolidColorBrush(
                    System.Windows.Media.Color.FromArgb(42, 255, 255, 255)),
                StrokeThickness = 18
            };
            Canvas.SetLeft(track, center - radius);
            Canvas.SetTop(track, center - radius);
            donut.Children.Add(track);
            var accumulated = 0d;
            for (var index = 0; index < categories.Count; index++)
            {
                var category = categories[index];
                var metric = useCategoryUnits ? category.Units : category.Value;
                var fraction = totalCategoryValue > 0 ? (double)(metric / totalCategoryValue) : 0;
                if (fraction <= 0)
                {
                    continue;
                }

                var color = new System.Windows.Media.SolidColorBrush(
                    categoryColors[index % categoryColors.Length]);
                if (fraction >= 0.999999)
                {
                    var fullRing = new Ellipse
                    {
                        Width = radius * 2,
                        Height = radius * 2,
                        Stroke = color,
                        StrokeThickness = 18,
                        ToolTip = category.Name
                    };
                    Canvas.SetLeft(fullRing, center - radius);
                    Canvas.SetTop(fullRing, center - radius);
                    donut.Children.Add(fullRing);
                    continue;
                }

                var startAngle = -90 + accumulated * 360;
                var endAngle = startAngle + fraction * 360;
                Point ToPoint(double angle)
                {
                    var radians = angle * Math.PI / 180;
                    return new Point(
                        center + radius * Math.Cos(radians),
                        center + radius * Math.Sin(radians));
                }

                var figure = new System.Windows.Media.PathFigure
                {
                    StartPoint = ToPoint(startAngle),
                    IsClosed = false
                };
                figure.Segments.Add(new System.Windows.Media.ArcSegment
                {
                    Point = ToPoint(endAngle),
                    Size = new System.Windows.Size(radius, radius),
                    IsLargeArc = fraction > 0.5,
                    SweepDirection = System.Windows.Media.SweepDirection.Clockwise
                });
                donut.Children.Add(new System.Windows.Shapes.Path
                {
                    Data = new System.Windows.Media.PathGeometry([figure]),
                    Stroke = color,
                    StrokeThickness = 18,
                    ToolTip = category.Name
                });
                accumulated += fraction;
            }

            var donutCenterLabel = new StackPanel
            {
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            };
            donutCenterLabel.Children.Add(new TextBlock
            {
                Text = categories.Count.ToString(CultureInfo.CurrentCulture),
                FontSize = 19,
                FontWeight = FontWeights.Bold,
                HorizontalAlignment = HorizontalAlignment.Center
            });
            donutCenterLabel.Children.Add(new TextBlock
            {
                Text = totalCategoryValue > 0 ? "categories" : "no stock",
                FontSize = 9,
                Foreground = System.Windows.Media.Brushes.LightGray,
                HorizontalAlignment = HorizontalAlignment.Center
            });
            var donutLayout = new Grid
            {
                Width = 210,
                Height = 210,
                HorizontalAlignment = HorizontalAlignment.Center
            };
            donutLayout.Children.Add(donut);
            donutLayout.Children.Add(donutCenterLabel);
            Grid.SetRow(donutLayout, 2);
            categoryPanel.Children.Add(donutLayout);

            var categoryRows = new StackPanel();
            var categoryScroll = new ScrollViewer
            {
                Content = categoryRows,
                MaxHeight = 132,
                VerticalAlignment = VerticalAlignment.Bottom,
                VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
                HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled
            };
            Grid.SetRow(categoryScroll, 3);
            categoryPanel.Children.Add(categoryScroll);

            for (var index = 0; index < categories.Count; index++)
            {
                var category = categories[index];
                var metric = useCategoryUnits ? category.Units : category.Value;
                var percentage = totalCategoryValue > 0
                    ? (double)(100m * metric / totalCategoryValue)
                    : 0;
                var row = new Grid { Margin = new Thickness(0, 2, 0, 2) };
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(12) });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(50) });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(88) });
                row.Children.Add(new Border
                {
                    Width = 7,
                    Height = 7,
                    CornerRadius = new CornerRadius(4),
                    Background = new System.Windows.Media.SolidColorBrush(
                        categoryColors[index % categoryColors.Length]),
                    VerticalAlignment = VerticalAlignment.Center
                });
                var name = new TextBlock
                {
                    Text = category.Name,
                    FontSize = 10,
                    TextTrimming = TextTrimming.CharacterEllipsis,
                    VerticalAlignment = VerticalAlignment.Center
                };
                Grid.SetColumn(name, 1);
                row.Children.Add(name);
                var percentageText = new TextBlock
                {
                    Text = $"{percentage:0.0}%",
                    FontSize = 10,
                    HorizontalAlignment = HorizontalAlignment.Right,
                    VerticalAlignment = VerticalAlignment.Center
                };
                Grid.SetColumn(percentageText, 2);
                row.Children.Add(percentageText);
                var valueText = new TextBlock
                {
                    Text = useCategoryUnits
                        ? $"{category.Units:N0} units"
                        : category.Value.ToString("C2", CultureInfo.CurrentCulture),
                    FontSize = 9,
                    Foreground = System.Windows.Media.Brushes.LightGray,
                    HorizontalAlignment = HorizontalAlignment.Right,
                    VerticalAlignment = VerticalAlignment.Center
                };
                Grid.SetColumn(valueText, 3);
                row.Children.Add(valueText);
                categoryRows.Children.Add(row);
            }
        }

        if (_usageAnalyticsConsented)
        {
            var analyticsPanel = new StackPanel { Margin = new Thickness(0, 0, 0, 14) };
            analyticsPanel.Children.Add(new TextBlock
            {
                Text = "Anonymous App Usage",
                FontSize = 18,
                FontWeight = FontWeights.SemiBold
            });
            if (_usageAnalyticsSummary is not null)
            {
                var analytics = _usageAnalyticsSummary;
                analyticsPanel.Children.Add(new TextBlock
                {
                    Text = $"Last {analytics.Days} days · opted-in members only · {analytics.TotalViews:N0} visits",
                    Margin = new Thickness(0, 4, 0, 8)
                });
                foreach (var pageViews in analytics.ByPage.OrderByDescending(item => item.Views))
                {
                    var pageName = pageViews.Page switch
                    {
                        "dashboard" => "Dashboard",
                        "inventory" => "Inventory",
                        "orders" => "Orders",
                        "reports" => "Reports",
                        "settings" => "Settings",
                        "users" => "Users",
                        _ => pageViews.Page
                    };
                    analyticsPanel.Children.Add(new TextBlock
                    {
                        Text = $"{pageName}: {pageViews.Views:N0}",
                        Margin = new Thickness(0, 2, 0, 2)
                    });
                }
                if (analytics.ByPage.Count == 0)
                {
                    analyticsPanel.Children.Add(new TextBlock
                    {
                        Text = "No opted-in page visits have been collected yet. Members can enable this in Settings → Security & Privacy.",
                        Foreground = System.Windows.Media.Brushes.LightGray,
                        TextWrapping = TextWrapping.Wrap
                    });
                }
                analyticsPanel.Children.Add(new TextBlock
                {
                    Text = "Counts are grouped by page, organization, and day. No person or inventory details are included. Past totals remain after a member opts out.",
                    TextWrapping = TextWrapping.Wrap,
                    Margin = new Thickness(0, 6, 0, 0),
                    Foreground = System.Windows.Media.Brushes.LightGray
                });
            }
            else if (!string.IsNullOrWhiteSpace(_usageAnalyticsError))
            {
                analyticsPanel.Children.Add(new TextBlock
                {
                    Text = _usageAnalyticsError,
                    TextWrapping = TextWrapping.Wrap
                });
            }
            var analyticsCard = CreateWorkspaceCard(analyticsPanel, new Thickness(0, 12, 0, 8));
            root.Children.Insert(root.Children.IndexOf(reportPanels), analyticsCard);
        }

        var grid = CreateDataGrid();
        grid.MinHeight = 0;
        grid.MaxHeight = 420;
        AddColumn(grid, "PRODUCT NAME", "Name", width: new DataGridLength(2, DataGridLengthUnitType.Star));
        AddColumn(grid, "UNITS ISSUED", "UnitsIssued");
        AddColumn(grid, "CURRENT STOCK", "Quantity");
        AddColumn(grid, "STOCK HEALTH", "StockHealth");
        AddColumn(grid, "STOCK VALUE", "StockValue", "C2");
        grid.ItemsSource = report.Products
            .Where(product => product.UnitsIssued > 0)
            .OrderByDescending(product => product.UnitsIssued)
            .Take(10)
            .Select(product => new
            {
                product.Name,
                product.UnitsIssued,
                product.Quantity,
                StockHealth = product.Quantity <= 25
                    ? "Critical"
                    : product.Quantity <= 50
                        ? "Low stock"
                        : "In stock",
                StockValue = product.Price * product.Quantity
            })
            .ToList();
        var productHeader = new Grid { Margin = new Thickness(0, 4, 0, 4) };
        productHeader.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        productHeader.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        productHeader.Children.Add(new TextBlock
        {
            Text = "Most Issued Products",
            FontSize = 15,
            FontWeight = FontWeights.SemiBold,
            VerticalAlignment = VerticalAlignment.Center
        });
        var viewInventory = new Button
        {
            Content = "View Inventory",
            Padding = new Thickness(10, 5, 10, 5),
            Margin = new Thickness(8, 0, 0, 0)
        };
        viewInventory.Click += InventoryNavButton_OnClick;
        Grid.SetColumn(viewInventory, 1);
        productHeader.Children.Add(viewInventory);
        var productPanel = new StackPanel();
        productPanel.Children.Add(productHeader);
        productPanel.Children.Add(grid);
        root.Children.Add(CreateWorkspaceCard(productPanel));

        var monthlyNet = report.MonthlyUnitsReceived - report.MonthlyUnitsIssued;
        var footerStats = new UniformGrid { Columns = 3, Margin = new Thickness(0, 12, 0, 0) };
        AddDashboardCard(
            footerStats,
            "TRANSACTIONS · THIS MONTH",
            report.MonthlyTransactionCount.ToString("N0"),
            "",
            blackBackground: true);
        AddDashboardCard(
            footerStats,
            "UNITS RECEIVED · THIS MONTH",
            report.MonthlyUnitsReceived.ToString("N0"),
            "",
            blackBackground: true);
        AddDashboardCard(
            footerStats,
            "NET STOCK MOVEMENT · THIS MONTH",
            $"{(monthlyNet >= 0 ? "+" : "")}{monthlyNet:N0} units",
            "",
            blackBackground: true);
        root.Children.Add(footerStats);
    }

    private void ExportReportCsv(InventoryReportInfo report, int days)
    {
        var saveDialog = new SaveFileDialog
        {
            FileName = $"stockwise-report-{days}-days.csv",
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
                string.Join(",", Csv("Inventory Report"), Csv($"Last {days} days")),
                string.Join(",", Csv("Period start"), Csv(report.PeriodStart)),
                string.Join(",", Csv("Products"), report.ProductCount.ToString(CultureInfo.InvariantCulture)),
                string.Join(",", Csv("Stock units"), report.StockUnits.ToString(CultureInfo.InvariantCulture)),
                string.Join(",", Csv("Inventory selling value"), report.InventoryValue.ToString("0.00", CultureInfo.InvariantCulture)),
                string.Join(",", Csv("Purchase order value across all tracked orders"), _reportPurchaseOrderValue.ToString("0.00", CultureInfo.InvariantCulture)),
                string.Join(",", Csv("Sales"), report.SalesCount.ToString(CultureInfo.InvariantCulture)),
                string.Join(",", Csv("Units sold"), report.UnitsSold.ToString(CultureInfo.InvariantCulture)),
                string.Join(",", Csv("Sales revenue"), report.SalesRevenue.ToString("0.00", CultureInfo.InvariantCulture)),
                string.Join(",", Csv("Sales revenue tracking since"), report.SalesRevenueTrackingSince),
                string.Join(",", Csv("Units received"), report.UnitsReceived.ToString(CultureInfo.InvariantCulture)),
                string.Join(",", Csv("Units issued"), report.UnitsIssued.ToString(CultureInfo.InvariantCulture)),
                string.Join(",", Csv("Stock transactions"), report.TransactionCount.ToString(CultureInfo.InvariantCulture)),
                "",
                string.Join(",", Csv("Daily stock movement"), Csv("Received value estimated using current selling prices")),
                string.Join(",", Csv("Date"), Csv("Units received"), Csv("Units issued"), Csv("Received stock value"))
            };
            lines.AddRange(report.DailyMovement.Select(movement => string.Join(",",
                Csv(movement.Day),
                movement.UnitsReceived.ToString(CultureInfo.InvariantCulture),
                movement.UnitsIssued.ToString(CultureInfo.InvariantCulture),
                movement.ReceivedValue.ToString("0.00", CultureInfo.InvariantCulture))));
            lines.Add("");
            lines.Add("Product,SKU,Category,Units Issued,Current Stock,Current Stock Value");
            lines.AddRange(report.Products.Select(product => string.Join(",",
                Csv(product.Name),
                Csv(product.Sku),
                Csv(product.Category),
                product.UnitsIssued.ToString(CultureInfo.InvariantCulture),
                product.Quantity.ToString(CultureInfo.InvariantCulture),
                (product.Price * product.Quantity).ToString("0.00", CultureInfo.InvariantCulture))));
            File.WriteAllText(saveDialog.FileName, "\uFEFF" + string.Join(Environment.NewLine, lines));
            SetWorkspaceStatus("Report exported.");
        }
        catch (IOException error)
        {
            SetWorkspaceStatus($"Could not export the report: {error.Message}");
        }
    }

    private static string FormatReportDate(string value)
    {
        if (DateTime.TryParse(
            value,
            CultureInfo.InvariantCulture,
            DateTimeStyles.AssumeUniversal,
            out var date))
        {
            return date.ToLocalTime().ToString("d", CultureInfo.CurrentCulture);
        }

        return "date unavailable";
    }

    private static string FormatComparison(int current, int previous)
    {
        if (previous == 0)
        {
            return current == 0 ? "No sales in either period" : "New sales in this period";
        }

        var percent = 100d * (current - previous) / previous;
        return $"{(percent >= 0 ? "+" : "−")}{Math.Abs(percent):0.0}% vs previous period";
    }

    private string FormatCompactCurrency(decimal value)
    {
        var currency = _accountSettings?.Currency ?? "USD";
        var symbol = currency switch
        {
            "USD" => "$",
            "PHP" => "₱",
            "EUR" => "€",
            _ => $"{currency} "
        };
        var absolute = Math.Abs(value);
        var compact = absolute >= 1_000_000m
            ? $"{value / 1_000_000m:N1}M"
            : absolute >= 1_000m
                ? $"{value / 1_000m:N1}K"
                : value.ToString("N0", CultureInfo.CurrentCulture);
        return symbol + compact;
    }

    private List<ReportMovementPoint> GetReportMovementPoints(
        InventoryReportInfo report,
        string groupBy)
    {
        if (groupBy == "Year" && report.YearlyMovement.Count > 0)
        {
            return report.YearlyMovement
                .OrderBy(item => item.Year)
                .Select(item => new ReportMovementPoint(
                    new DateTime(item.Year, 1, 1),
                    item.Year.ToString(CultureInfo.InvariantCulture),
                    item.UnitsReceived,
                    item.UnitsIssued,
                    item.ReceivedValue))
                .ToList();
        }

        var points = new Dictionary<DateTime, ReportMovementPoint>();
        foreach (var movement in report.DailyMovement)
        {
            var dateText = movement.Day.Length >= 10 ? movement.Day[..10] : movement.Day;
            var date = DateTime.ParseExact(
                dateText,
                "yyyy-MM-dd",
                CultureInfo.InvariantCulture);
            var bucket = groupBy switch
            {
                "Week" => date.AddDays(-(((int)date.DayOfWeek + 6) % 7)),
                "Month" => new DateTime(date.Year, date.Month, 1),
                "Year" => new DateTime(date.Year, 1, 1),
                _ => date
            };
            var label = groupBy switch
            {
                "Week" => $"Week of {bucket.ToString("MM/dd", CultureInfo.CurrentCulture)}",
                "Month" => bucket.ToString("MMM yy", CultureInfo.CurrentCulture),
                "Year" => bucket.ToString("yyyy", CultureInfo.InvariantCulture),
                _ => bucket.ToString("MM/dd", CultureInfo.CurrentCulture)
            };
            if (points.TryGetValue(bucket, out var existing))
            {
                points[bucket] = existing with
                {
                    UnitsReceived = existing.UnitsReceived + movement.UnitsReceived,
                    UnitsIssued = existing.UnitsIssued + movement.UnitsIssued,
                    ReceivedValue = existing.ReceivedValue + movement.ReceivedValue
                };
            }
            else
            {
                points.Add(bucket, new ReportMovementPoint(
                    bucket,
                    label,
                    movement.UnitsReceived,
                    movement.UnitsIssued,
                    movement.ReceivedValue));
            }
        }

        if (groupBy == "Day" && points.Count > 0)
        {
            var lastDate = points.Keys.Max();
            var firstDate = lastDate.AddDays(-364);
            for (var date = firstDate; date <= lastDate; date = date.AddDays(1))
            {
                if (!points.ContainsKey(date))
                {
                    points[date] = new ReportMovementPoint(
                        date,
                        date.ToString("MM/dd", CultureInfo.CurrentCulture),
                        0,
                        0,
                        0);
                }
            }
        }

        return points.OrderBy(item => item.Key).Select(item => item.Value).ToList();
    }

    private sealed record ReportMovementPoint(
        DateTime Date,
        string Label,
        int UnitsReceived,
        int UnitsIssued,
        decimal ReceivedValue);
}
