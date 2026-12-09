using System.Collections.ObjectModel;
using System.Globalization;
using System.Text.Json;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Data;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Microsoft.Win32;
using StockWise.Desktop.Models;
using StockWise.Desktop.Services;

namespace StockWise.Desktop;

public partial class MainWindow
{

    private async Task LoadOrdersPageAsync()
    {
        if (_apiClient is null)
        {
            return;
        }
        try
        {
            var organizationId = RequireOrganization().OrganizationId;
            _purchaseOrders = await _apiClient.GetPurchaseOrdersAsync(organizationId);
            BuildOrdersPage();
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(error.Message);
        }
    }

    private void BuildOrdersPage()
    {
        var root = BeginPage(
            OrdersPage,
            "Orders",
            "Track ordered quantities and receive deliveries into inventory.");

        var title = (TextBlock)root.Children[0];
        var description = (TextBlock)root.Children[1];
        root.Children.Clear();

        title.FontSize = 36;
        description.FontSize = 13;
        description.Margin = new Thickness(0, 6, 0, 0);
        var header = new Grid { Margin = new Thickness(0, 0, 0, 12) };
        header.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        header.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        var heading = new StackPanel { VerticalAlignment = VerticalAlignment.Bottom };
        heading.Children.Add(title);
        heading.Children.Add(description);
        header.Children.Add(heading);

        var toolbar = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right,
            VerticalAlignment = VerticalAlignment.Bottom
        };
        Grid.SetColumn(toolbar, 1);
        header.Children.Add(toolbar);
        root.Children.Add(header);
        var historyButton = AddButton(toolbar, "History", async (_, _) => await ShowOrderHistoryAsync());
        historyButton.MinHeight = 38;
        historyButton.Margin = new Thickness(0, 0, 8, 0);
        var createOrderButton = AddButton(toolbar, "Create order", async (_, _) => await ShowOrderDialogAsync(null), true);
        createOrderButton.IsEnabled = _products.Count > 0;
        createOrderButton.MinHeight = 38;
        createOrderButton.Margin = new Thickness(0);

        var dateFilters = new Border
        {
            BorderBrush = (Brush)Application.Current.FindResource("BorderBrush"),
            BorderThickness = new Thickness(1),
            Background = new SolidColorBrush(Color.FromArgb(18, 0, 0, 0)),
            Padding = new Thickness(12, 10, 12, 10),
            Margin = new Thickness(0, 0, 0, 12)
        };
        root.Children.Add(dateFilters);
        var dateFilterGrid = new Grid();
        dateFilterGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        dateFilterGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        dateFilterGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        dateFilterGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        dateFilterGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        dateFilters.Child = dateFilterGrid;
        var datePickerSurface = new SolidColorBrush(Color.FromRgb(16, 23, 31));
        var datePickerText = new SolidColorBrush(Color.FromRgb(246, 247, 249));
        var datePickerBorder = (Brush)Application.Current.FindResource("BorderBrush");
        var datePickerTextStyle = (Style)Application.Current.FindResource("OrdersDatePickerTextBoxStyle");
        var calendarStyle = new Style(typeof(System.Windows.Controls.Calendar));
        calendarStyle.Setters.Add(new Setter(Control.BackgroundProperty, datePickerSurface));
        calendarStyle.Setters.Add(new Setter(Control.ForegroundProperty, datePickerText));
        calendarStyle.Setters.Add(new Setter(Control.BorderBrushProperty, datePickerBorder));
        calendarStyle.Setters.Add(new Setter(Control.BorderThicknessProperty, new Thickness(1)));
        var calendarDayStyle = new Style(typeof(CalendarDayButton));
        calendarDayStyle.Setters.Add(new Setter(Control.ForegroundProperty, datePickerText));
        var calendarNavigationStyle = new Style(typeof(CalendarButton));
        calendarNavigationStyle.Setters.Add(new Setter(Control.ForegroundProperty, datePickerText));
        calendarNavigationStyle.Setters.Add(new Setter(Control.BackgroundProperty, datePickerSurface));
        calendarStyle.Resources.Add(typeof(CalendarDayButton), calendarDayStyle);
        calendarStyle.Resources.Add(typeof(CalendarButton), calendarNavigationStyle);
        void StyleDatePicker(DatePicker datePicker)
        {
            datePicker.Background = datePickerSurface;
            datePicker.Foreground = datePickerText;
            datePicker.BorderBrush = datePickerBorder;
            datePicker.Padding = new Thickness(8, 0, 8, 0);
            datePicker.CalendarStyle = calendarStyle;
            datePicker.Resources.Add(typeof(DatePickerTextBox), datePickerTextStyle);
        }
        var fromFilter = new StackPanel
        {
            Orientation = Orientation.Vertical,
            Margin = new Thickness(0, 0, 10, 0)
        };
        fromFilter.Children.Add(new TextBlock
        {
            Text = "FROM",
            FontSize = 10,
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 0, 0, 4)
        });
        var startDate = new DatePicker
        {
            Width = 122,
            Height = 34
        };
        StyleDatePicker(startDate);
        fromFilter.Children.Add(startDate);
        dateFilterGrid.Children.Add(fromFilter);

        var toFilter = new StackPanel
        {
            Orientation = Orientation.Vertical
        };
        toFilter.Children.Add(new TextBlock
        {
            Text = "TO",
            FontSize = 10,
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 0, 0, 4)
        });
        var endDate = new DatePicker
        {
            Width = 122,
            Height = 34
        };
        StyleDatePicker(endDate);
        toFilter.Children.Add(endDate);
        Grid.SetColumn(toFilter, 1);
        dateFilterGrid.Children.Add(toFilter);

        var clearDatesButton = new Button
        {
            Content = "Clear dates",
            Padding = new Thickness(4, 0, 4, 0),
            MinHeight = 34,
            Foreground = (Brush)Application.Current.FindResource("AccentBrush"),
            Background = System.Windows.Media.Brushes.Transparent,
            BorderThickness = new Thickness(0),
            VerticalAlignment = VerticalAlignment.Bottom,
            Visibility = Visibility.Collapsed
        };
        Grid.SetColumn(clearDatesButton, 3);
        dateFilterGrid.Children.Add(clearDatesButton);
        var filterResultCount = new TextBlock
        {
            VerticalAlignment = VerticalAlignment.Bottom,
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(10, 0, 0, 9),
            Visibility = Visibility.Collapsed
        };
        Grid.SetColumn(filterResultCount, 4);
        dateFilterGrid.Children.Add(filterResultCount);

        if (_products.Count == 0)
        {
            root.Children.Add(new TextBlock
            {
                Text = "Add products to inventory before creating an order.",
                Foreground = System.Windows.Media.Brushes.LightGray,
                Margin = new Thickness(0, 0, 0, 10)
            });
        }

        var orderList = new StackPanel();
        root.Children.Add(orderList);
        var ordersView = CollectionViewSource.GetDefaultView(_purchaseOrders);
        ordersView.Filter = value =>
        {
            if (value is not PurchaseOrderInfo order
                || !DateTime.TryParse(order.CreatedAt, CultureInfo.InvariantCulture, DateTimeStyles.AssumeLocal, out var createdAt))
            {
                return false;
            }
            var orderDate = createdAt.ToLocalTime().Date;
            return (!startDate.SelectedDate.HasValue || orderDate >= startDate.SelectedDate.Value.Date)
                && (!endDate.SelectedDate.HasValue || orderDate <= endDate.SelectedDate.Value.Date);
        };
        void ConfigureItemColumns(Grid grid)
        {
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(160) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(110) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(130) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(130) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(110) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(126) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        }

        void RenderOrders()
        {
            orderList.Children.Clear();
            var filteredOrders = ordersView.Cast<object>().OfType<PurchaseOrderInfo>().ToList();
            if (filteredOrders.Count == 0)
            {
                orderList.Children.Add(CreateWorkspaceCard(new TextBlock
                {
                    Text = _purchaseOrders.Count == 0
                        ? "No purchase order yet. Orders stay separate from on-hand inventory until you receive them."
                        : "No purchase orders in this date range. Try changing the start or end date.",
                    TextWrapping = TextWrapping.Wrap,
                    Margin = new Thickness(0, 8, 0, 8)
                }));
            }
            foreach (var order in filteredOrders)
            {
                var cardContent = new StackPanel();
                var card = CreateWorkspaceCard(cardContent, new Thickness(0, 0, 0, 10));
                var heading = new Grid { Margin = new Thickness(0, 0, 0, 10) };
                heading.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1.15, GridUnitType.Star) });
                heading.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(0.85, GridUnitType.Star) });
                heading.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                heading.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                var details = new StackPanel();
                details.Children.Add(new TextBlock
                {
                    Text = $"Order #{order.OrderNumber}",
                    FontSize = 16,
                    FontWeight = FontWeights.SemiBold
                });
                var createdAt = DateTime.TryParse(
                    order.CreatedAt,
                    CultureInfo.InvariantCulture,
                    DateTimeStyles.AssumeUniversal,
                    out var parsedCreatedAt)
                    ? parsedCreatedAt.ToLocalTime().ToString("g", CultureInfo.CurrentCulture)
                    : order.CreatedAt;
                details.Children.Add(new TextBlock
                {
                    Text = $"{createdAt} · {order.CreatedByEmail}",
                    FontSize = 12,
                    Foreground = System.Windows.Media.Brushes.LightGray,
                    Margin = new Thickness(0, 4, 0, 0)
                });
                if (!string.IsNullOrWhiteSpace(order.Notes))
                {
                    details.Children.Add(new TextBlock
                    {
                        Text = order.Notes,
                        TextWrapping = TextWrapping.Wrap,
                        Margin = new Thickness(0, 6, 0, 0)
                    });
                }
                var orderTotal = order.Items.Sum(item => item.QuantityOrdered * item.UnitPrice);
                details.Children.Add(new TextBlock
                {
                    Text = $"Order value: {orderTotal.ToString("C2", CultureInfo.CurrentCulture)}",
                    FontSize = 11,
                    FontWeight = FontWeights.SemiBold,
                    Margin = new Thickness(0, 6, 0, 0)
                });
                heading.Children.Add(details);
                var status = order.Status.Equals("Received", StringComparison.OrdinalIgnoreCase)
                    ? "Done"
                    : order.Status;
                var statusBorder = new Border
                {
                    BorderBrush = order.Status.Equals(
                        "Received",
                        StringComparison.OrdinalIgnoreCase)
                        ? System.Windows.Media.Brushes.LightGreen
                        : (Brush)Application.Current.FindResource("AccentBrush"),
                    BorderThickness = new Thickness(1),
                    Padding = new Thickness(8, 4, 8, 4),
                    Margin = new Thickness(0, 0, 12, 0),
                    VerticalAlignment = VerticalAlignment.Top,
                    HorizontalAlignment = HorizontalAlignment.Left,
                    Child = new TextBlock
                    {
                        Text = status,
                        FontSize = 10,
                        VerticalAlignment = VerticalAlignment.Center
                    }
                };
                Grid.SetColumn(statusBorder, 1);
                heading.Children.Add(statusBorder);
                var actions = new StackPanel
                {
                    Orientation = Orientation.Horizontal,
                    HorizontalAlignment = HorizontalAlignment.Right
                };
                if (order.Status.Equals("Open", StringComparison.OrdinalIgnoreCase))
                {
                    var edit = AddButton(actions, "Edit order", async (_, _) => await ShowOrderDialogAsync(order));
                    edit.MinHeight = 34;
                }
                var delete = AddButton(actions, "Delete", async (_, _) => await DeleteOrderAsync(order));
                delete.MinHeight = 34;
                delete.Foreground = new SolidColorBrush(Color.FromRgb(248, 113, 113));
                delete.BorderBrush = new SolidColorBrush(Color.FromRgb(248, 113, 113));
                Grid.SetColumn(actions, 2);
                heading.Children.Add(actions);
                cardContent.Children.Add(heading);
                cardContent.Children.Add(CreateOrderSeparator(new Thickness(0, 0, 0, 8)));

                var itemRows = new StackPanel { MinWidth = 980 };
                var itemHeader = new Grid { MinHeight = 24 };
                ConfigureItemColumns(itemHeader);
                var headerForeground = System.Windows.Media.Brushes.LightGray;
                AddOrderCell(itemHeader, "PRODUCT", 0, fontSize: 10, foreground: headerForeground, fontWeight: FontWeights.SemiBold);
                AddOrderCell(itemHeader, "ORDERED", 1, fontSize: 10, foreground: headerForeground, fontWeight: FontWeights.SemiBold);
                AddOrderCell(itemHeader, "UNIT VALUE", 2, fontSize: 10, foreground: headerForeground, fontWeight: FontWeights.SemiBold);
                AddOrderCell(itemHeader, "LINE VALUE", 3, fontSize: 10, foreground: headerForeground, fontWeight: FontWeights.SemiBold);
                AddOrderCell(itemHeader, "RECEIVED", 4, fontSize: 10, foreground: headerForeground, fontWeight: FontWeights.SemiBold);
                AddOrderCell(itemHeader, "REMAINING", 5, fontSize: 10, foreground: headerForeground, fontWeight: FontWeights.SemiBold);
                AddOrderCell(itemHeader, "RECEIVE DELIVERY", 6, fontSize: 10, foreground: headerForeground, fontWeight: FontWeights.SemiBold);
                itemRows.Children.Add(itemHeader);
                itemRows.Children.Add(CreateOrderSeparator(new Thickness(0, 0, 0, 0)));
                foreach (var item in order.Items)
                {
                    var itemRow = new Grid { MinHeight = 54 };
                    ConfigureItemColumns(itemRow);
                    var productDetails = new StackPanel
                    {
                        VerticalAlignment = VerticalAlignment.Center,
                        Margin = new Thickness(12, 5, 8, 5),
                        ToolTip = item.ProductName
                    };
                    productDetails.Children.Add(new TextBlock
                    {
                        Text = item.ProductName,
                        FontWeight = FontWeights.SemiBold,
                        TextTrimming = TextTrimming.CharacterEllipsis
                    });
                    productDetails.Children.Add(new TextBlock
                    {
                        Text = item.Sku,
                        FontSize = 10,
                        Foreground = System.Windows.Media.Brushes.LightGray,
                        Margin = new Thickness(0, 3, 0, 0),
                        TextTrimming = TextTrimming.CharacterEllipsis
                    });
                    Grid.SetColumn(productDetails, 0);
                    itemRow.Children.Add(productDetails);
                    AddOrderCell(itemRow, item.QuantityOrdered.ToString(CultureInfo.CurrentCulture), 1);
                    AddOrderCell(itemRow, item.UnitPrice.ToString("C2", CultureInfo.CurrentCulture), 2);
                    AddOrderCell(itemRow, (item.QuantityOrdered * item.UnitPrice).ToString("C2", CultureInfo.CurrentCulture), 3);
                    AddOrderCell(itemRow, item.QuantityReceived.ToString(CultureInfo.CurrentCulture), 4);
                    AddOrderCell(itemRow, item.QuantityRemaining.ToString(CultureInfo.CurrentCulture), 5);
                    if (item.QuantityRemaining > 0)
                    {
                        var delivery = new StackPanel
                        {
                            VerticalAlignment = VerticalAlignment.Center,
                            Margin = new Thickness(0, 4, 8, 4)
                        };
                        var deliveryControls = new StackPanel
                        {
                            Orientation = Orientation.Horizontal,
                            VerticalAlignment = VerticalAlignment.Center
                        };
                        var quantity = new TextBox
                        {
                            Width = 88,
                            Height = 36,
                            MinHeight = 36,
                            Padding = new Thickness(9, 0, 9, 0),
                            Margin = new Thickness(0, 0, 6, 0),
                            ToolTip = $"Quantity received for {item.ProductName}"
                        };
                        quantity.PreviewTextInput += (_, args) =>
                            args.Handled = args.Text.Any(character => !char.IsDigit(character));
                        DataObject.AddPastingHandler(quantity, (_, args) =>
                        {
                            if (args.DataObject.GetDataPresent(typeof(string))
                                && args.DataObject.GetData(typeof(string)) is string pasted
                                && pasted.Any(character => !char.IsDigit(character)))
                            {
                                args.CancelCommand();
                            }
                        });
                        deliveryControls.Children.Add(quantity);
                        var receiveError = new TextBlock
                        {
                            Foreground = new SolidColorBrush(Color.FromRgb(248, 113, 113)),
                            FontSize = 11,
                            TextWrapping = TextWrapping.Wrap,
                            Visibility = Visibility.Collapsed,
                            Margin = new Thickness(0, 4, 0, 0)
                        };
                        var receive = new Button
                        {
                            Content = "Receive",
                            MinHeight = 36,
                            Padding = new Thickness(10, 6, 10, 6)
                        };
                        if (Application.Current.TryFindResource("PrimaryButton") is Style primaryButtonStyle)
                        {
                            receive.Style = primaryButtonStyle;
                        }
                        receive.Click += async (_, _) =>
                            await ReceiveOrderItemsAsync(order, item, quantity.Text, receiveError, receive);
                        deliveryControls.Children.Add(receive);
                        delivery.Children.Add(deliveryControls);
                        delivery.Children.Add(receiveError);
                        Grid.SetColumn(delivery, 6);
                        itemRow.Children.Add(delivery);
                    }
                    else
                    {
                        AddOrderCell(itemRow, "Received", 6);
                    }
                    itemRows.Children.Add(itemRow);
                    itemRows.Children.Add(CreateOrderSeparator(new Thickness(0, 0, 0, 0)));
                }
                cardContent.Children.Add(new ScrollViewer
                {
                    Content = itemRows,
                    HorizontalScrollBarVisibility = ScrollBarVisibility.Auto,
                    VerticalScrollBarVisibility = ScrollBarVisibility.Disabled
                });
                orderList.Children.Add(card);
            }
        }
        void RefreshDateFilter()
        {
            startDate.DisplayDateEnd = endDate.SelectedDate;
            endDate.DisplayDateStart = startDate.SelectedDate;
            var hasDateFilter = startDate.SelectedDate.HasValue || endDate.SelectedDate.HasValue;
            clearDatesButton.Visibility = hasDateFilter ? Visibility.Visible : Visibility.Collapsed;
            filterResultCount.Visibility = hasDateFilter ? Visibility.Visible : Visibility.Collapsed;
            ordersView.Refresh();
            var filteredCount = ordersView.Cast<object>().OfType<PurchaseOrderInfo>().Count();
            filterResultCount.Text = $"{filteredCount:N0} {(filteredCount == 1 ? "order" : "orders")}";
            RenderOrders();
        }
        startDate.SelectedDateChanged += (_, _) => RefreshDateFilter();
        endDate.SelectedDateChanged += (_, _) => RefreshDateFilter();
        clearDatesButton.Click += (_, _) =>
        {
            startDate.SelectedDate = null;
            endDate.SelectedDate = null;
            RefreshDateFilter();
        };
        RenderOrders();
        var latestOrder = _purchaseOrders
            .Select(order => DateTime.TryParse(order.CreatedAt, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal, out var createdAt)
                ? (DateTime?)createdAt.ToUniversalTime()
                : null)
            .Where(createdAt => createdAt.HasValue)
            .Max();
        var lastOrderText = latestOrder.HasValue
            ? $"Last order placed · {FormatRelativeTime(DateTime.UtcNow - latestOrder.Value)}"
            : "Last order placed · No orders yet";
        var stats = new UniformGrid { Columns = 3, Margin = new Thickness(0, 12, 0, 0) };
        AddOrderStatCard(stats, "◷", "ORDERS TRACKED", _purchaseOrders.Count.ToString("N0"));
        AddOrderStatCard(stats, "◇", "OPEN ORDERS", _purchaseOrders.Count(order => !order.Status.Equals("Received", StringComparison.OrdinalIgnoreCase)).ToString("N0"));
        AddOrderStatCard(stats, "◷", "LAST ORDER PLACED", lastOrderText.Replace("Last order placed · ", "", StringComparison.Ordinal));
        root.Children.Add(stats);
    }

    private static void AddOrderStatCard(Panel panel, string icon, string label, string value)
    {
        var content = new Grid();
        content.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(34) });
        content.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        var iconText = new TextBlock
        {
            Text = icon,
            FontSize = 18,
            Foreground = System.Windows.Media.Brushes.LightGray,
            VerticalAlignment = VerticalAlignment.Center
        };
        content.Children.Add(iconText);
        var details = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
        details.Children.Add(new TextBlock
        {
            Text = label,
            FontSize = 9,
            Foreground = System.Windows.Media.Brushes.LightGray
        });
        details.Children.Add(new TextBlock
        {
            Text = value,
            FontSize = 16,
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 3, 0, 0),
            TextTrimming = TextTrimming.CharacterEllipsis
        });
        Grid.SetColumn(details, 1);
        content.Children.Add(details);
        panel.Children.Add(new Border
        {
            Background = new SolidColorBrush(Color.FromRgb(5, 10, 18)),
            BorderBrush = (Brush)Application.Current.FindResource("BorderBrush"),
            BorderThickness = new Thickness(1),
            Padding = new Thickness(16),
            Margin = new Thickness(0, 0, 12, 0),
            Child = content
        });
    }

    private static void AddOrderCell(
        Grid row,
        string text,
        int column,
        HorizontalAlignment alignment = HorizontalAlignment.Left,
        double fontSize = 12,
        Brush? foreground = null,
        FontWeight? fontWeight = null)
    {
        var cell = new TextBlock
        {
            Text = text,
            VerticalAlignment = VerticalAlignment.Center,
            HorizontalAlignment = alignment,
            Margin = new Thickness(12, 4, 8, 4),
            TextTrimming = TextTrimming.CharacterEllipsis,
            FontSize = fontSize,
            FontWeight = fontWeight ?? FontWeights.Normal
        };
        if (foreground is not null)
        {
            cell.Foreground = foreground;
        }
        Grid.SetColumn(cell, column);
        row.Children.Add(cell);
    }

    private static Border CreateOrderSeparator(Thickness margin) =>
        new()
        {
            Height = 1,
            Background = (Brush)Application.Current.FindResource("BorderBrush"),
            Margin = margin
        };

    private static void AddOrderColumnSeparators(Grid row)
    {
        var brush = (Brush)Application.Current.FindResource("BorderBrush");
        for (var column = 1; column < row.ColumnDefinitions.Count; column++)
        {
            var separator = new Border
            {
                BorderBrush = brush,
                BorderThickness = new Thickness(1, 0, 0, 0),
                HorizontalAlignment = HorizontalAlignment.Left,
                IsHitTestVisible = false
            };
            Grid.SetColumn(separator, column);
            if (row.RowDefinitions.Count > 1)
            {
                Grid.SetRowSpan(separator, row.RowDefinitions.Count);
            }
            row.Children.Add(separator);
        }
    }

    private static string FormatRelativeTime(TimeSpan elapsed)
    {
        if (elapsed < TimeSpan.Zero || elapsed < TimeSpan.FromMinutes(1)) return "Just now";
        if (elapsed < TimeSpan.FromHours(1)) return $"{(int)elapsed.TotalMinutes} min{(elapsed.TotalMinutes < 2 ? "" : "s")} ago";
        if (elapsed < TimeSpan.FromDays(1)) return $"{(int)elapsed.TotalHours} hour{(elapsed.TotalHours < 2 ? "" : "s")} ago";
        return $"{(int)elapsed.TotalDays} day{(elapsed.TotalDays < 2 ? "" : "s")} ago";
    }

    private async Task ShowOrderDialogAsync(PurchaseOrderInfo? current)
    {
        if (_apiClient is null)
        {
            return;
        }
        var dialog = new Window
        {
            Title = current is null ? "Create purchase order" : $"Edit order #{current.OrderNumber}",
            Owner = this,
            Width = 820,
            Height = 660,
            MinWidth = 700,
            WindowStartupLocation = WindowStartupLocation.CenterOwner
        };
        var panel = new DockPanel { Margin = new Thickness(18) };
        var body = new StackPanel();
        var scroll = new ScrollViewer
        {
            Content = body,
            VerticalScrollBarVisibility = ScrollBarVisibility.Hidden,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled
        };
        var actions = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 12, 0, 0)
        };
        DockPanel.SetDock(actions, Dock.Bottom);
        panel.Children.Add(actions);
        panel.Children.Add(scroll);
        dialog.Content = panel;

        body.Children.Add(new TextBlock
        {
            Text = current is null ? "Add products and quantities to this order." : "Update products, quantities, or notes before receiving.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 0, 0, 14)
        });
        body.Children.Add(new TextBlock
        {
            Text = "PRODUCTS",
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 0, 0, 7)
        });
        var lines = new ObservableCollection<PurchaseOrderLineInput>();
        if (current is not null)
        {
            foreach (var item in current.Items)
            {
                lines.Add(new PurchaseOrderLineInput(item.ProductId, item.QuantityOrdered, item.UnitPrice));
            }
        }
        var productCombo = new ComboBox
        {
            MinHeight = 36
        };
        var quantityInput = new TextBox
        {
            MinHeight = 36,
            VerticalContentAlignment = VerticalAlignment.Center
        };
        var unitPrice = new TextBox
        {
            MinHeight = 36,
            VerticalContentAlignment = VerticalAlignment.Center
        };
        var itemInputs = new Grid { Margin = new Thickness(0, 0, 0, 12) };
        itemInputs.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        itemInputs.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(100) });
        itemInputs.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(140) });
        itemInputs.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(112) });
        itemInputs.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        itemInputs.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        itemInputs.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        var productLabel = new TextBlock { Text = "Product", Margin = new Thickness(0, 0, 8, 4) };
        var quantityLabel = new TextBlock { Text = "Quantity", Margin = new Thickness(0, 0, 8, 4) };
        var priceLabel = new TextBlock { Text = "Unit value (USD)", Margin = new Thickness(0, 0, 8, 4) };
        var lineValueLabel = new TextBlock { Text = "Line value", Margin = new Thickness(0, 0, 8, 4) };
        itemInputs.Children.Add(productLabel);
        Grid.SetColumn(quantityLabel, 1);
        itemInputs.Children.Add(quantityLabel);
        Grid.SetColumn(priceLabel, 2);
        itemInputs.Children.Add(priceLabel);
        Grid.SetColumn(lineValueLabel, 3);
        itemInputs.Children.Add(lineValueLabel);
        Grid.SetRow(productCombo, 1);
        productCombo.Margin = new Thickness(0, 0, 8, 0);
        itemInputs.Children.Add(productCombo);
        Grid.SetColumn(quantityInput, 1);
        Grid.SetRow(quantityInput, 1);
        quantityInput.Margin = new Thickness(0, 0, 8, 0);
        itemInputs.Children.Add(quantityInput);
        Grid.SetColumn(unitPrice, 2);
        Grid.SetRow(unitPrice, 1);
        unitPrice.Margin = new Thickness(0, 0, 8, 0);
        itemInputs.Children.Add(unitPrice);
        var pendingLineValue = new TextBlock
        {
            Text = 0m.ToString("C2", CultureInfo.CurrentCulture),
            VerticalAlignment = VerticalAlignment.Center,
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 0, 8, 0)
        };
        Grid.SetColumn(pendingLineValue, 3);
        Grid.SetRow(pendingLineValue, 1);
        itemInputs.Children.Add(pendingLineValue);
        var addItemButton = new Button
        {
            Content = "Add product",
            MinHeight = 36,
            Padding = new Thickness(12, 7, 12, 7)
        };
        itemInputs.Children.Add(addItemButton);
        Grid.SetColumn(addItemButton, 4);
        Grid.SetRow(addItemButton, 1);
        addItemButton.VerticalAlignment = VerticalAlignment.Bottom;
        void UpdatePendingLineValue()
        {
            pendingLineValue.Text =
                int.TryParse(quantityInput.Text, NumberStyles.None, CultureInfo.InvariantCulture, out var quantity)
                && decimal.TryParse(unitPrice.Text, NumberStyles.Number, CultureInfo.InvariantCulture, out var price)
                    ? (quantity * price).ToString("C2", CultureInfo.CurrentCulture)
                    : 0m.ToString("C2", CultureInfo.CurrentCulture);
        }
        quantityInput.TextChanged += (_, _) => UpdatePendingLineValue();
        unitPrice.TextChanged += (_, _) => UpdatePendingLineValue();
        body.Children.Add(itemInputs);
        body.Children.Add(CreateOrderSeparator(new Thickness(0, 0, 0, 10)));

        var usedProducts = new StackPanel();
        var lineHeaderSeparator = CreateOrderSeparator(new Thickness(0, 0, 0, 4));
        var lineHeaders = new Grid { Margin = new Thickness(0, 5, 0, 4) };
        lineHeaders.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        lineHeaders.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(90) });
        lineHeaders.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(130) });
        lineHeaders.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(130) });
        lineHeaders.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        AddOrderCell(lineHeaders, "PRODUCT", 0, HorizontalAlignment.Left);
        AddOrderCell(lineHeaders, "QUANTITY", 1, HorizontalAlignment.Right);
        AddOrderCell(lineHeaders, "UNIT VALUE", 2, HorizontalAlignment.Right);
        AddOrderCell(lineHeaders, "LINE VALUE", 3, HorizontalAlignment.Right);
        body.Children.Add(lineHeaders);
        body.Children.Add(lineHeaderSeparator);
        body.Children.Add(usedProducts);
        body.Children.Add(CreateOrderSeparator(new Thickness(0, 8, 0, 0)));
        var totalText = new TextBlock
        {
            FontSize = 15,
            FontWeight = FontWeights.SemiBold,
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 10, 0, 14)
        };
        body.Children.Add(totalText);
        body.Children.Add(CreateOrderSeparator(new Thickness(0, 0, 0, 10)));
        var notes = AddTextField(body, "NOTES (OPTIONAL)", current?.Notes ?? "");
        notes.MaxLength = 1000;
        var errorText = new TextBlock
        {
            Foreground = System.Windows.Media.Brushes.OrangeRed,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 8, 0, 0)
        };
        body.Children.Add(errorText);
        var invalidFields = new HashSet<string>(StringComparer.Ordinal);

        void RefreshProductOptions()
        {
            var existingIds = lines.Select(line => line.ProductId).ToHashSet();
            var availableProducts = _products
                .Where(product => !existingIds.Contains(product.ProductId))
                .ToList();
            productCombo.Items.Clear();
            productCombo.Items.Add(new ComboBoxItem
            {
                Content = "Choose a product",
                IsEnabled = false
            });
            foreach (var product in availableProducts)
            {
                productCombo.Items.Add(new ComboBoxItem
                {
                    Content = $"{product.ProductName} ({product.Sku})",
                    Tag = product
                });
            }
            productCombo.SelectedIndex = 0;
            addItemButton.IsEnabled = availableProducts.Count > 0;
        }

        void UpdateLineValue(int productId, TextBox lineQuantity, TextBox linePrice, TextBlock lineTotal)
        {
            var lineIndex = lines.ToList().FindIndex(line => line.ProductId == productId);
            if (lineIndex < 0)
            {
                return;
            }
            var quantityKey = $"quantity:{productId}";
            var priceKey = $"price:{productId}";
            var line = lines[lineIndex];
            if (int.TryParse(lineQuantity.Text, NumberStyles.None, CultureInfo.InvariantCulture, out var updatedQuantity)
                && updatedQuantity > 0)
            {
                line = line with { Quantity = updatedQuantity };
                invalidFields.Remove(quantityKey);
            }
            else
            {
                invalidFields.Add(quantityKey);
            }
            if (decimal.TryParse(linePrice.Text, NumberStyles.Number, CultureInfo.InvariantCulture, out var updatedPrice)
                && updatedPrice >= 0
                && updatedPrice <= 999999999999.99m)
            {
                line = line with { UnitPrice = updatedPrice };
                invalidFields.Remove(priceKey);
            }
            else
            {
                invalidFields.Add(priceKey);
            }
            lines[lineIndex] = line;
            lineTotal.Text = (line.Quantity * line.UnitPrice).ToString("C2", CultureInfo.CurrentCulture);
            totalText.Text = $"Order value: {lines.Sum(item => item.Quantity * item.UnitPrice).ToString("C2", CultureInfo.CurrentCulture)}";
        }

        void RenderOrderLines()
        {
            usedProducts.Children.Clear();
            if (lines.Count == 0)
            {
                lineHeaders.Visibility = Visibility.Collapsed;
                lineHeaderSeparator.Visibility = Visibility.Collapsed;
                usedProducts.Children.Add(new TextBlock
                {
                    Text = "No products added yet. Enter the quantity and unit value above, then click Add product.",
                    Foreground = System.Windows.Media.Brushes.LightGray,
                    Margin = new Thickness(8, 8, 8, 8)
                });
            }
            else
            {
                lineHeaders.Visibility = Visibility.Visible;
                lineHeaderSeparator.Visibility = Visibility.Visible;
            }
            foreach (var line in lines.ToList())
            {
                var product = _products.FirstOrDefault(item => item.ProductId == line.ProductId);
                var row = new Grid { Margin = new Thickness(0, 3, 0, 3) };
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(90) });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(130) });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(130) });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                row.Children.Add(new TextBlock
                {
                    Text = product?.ProductName ?? $"Product #{line.ProductId}",
                    VerticalAlignment = VerticalAlignment.Center,
                    Margin = new Thickness(8, 4, 8, 4),
                    TextTrimming = TextTrimming.CharacterEllipsis
                });
                var lineQuantity = new TextBox
                {
                    Text = line.Quantity.ToString(CultureInfo.InvariantCulture),
                    MinHeight = 30,
                    VerticalContentAlignment = VerticalAlignment.Center,
                    TextAlignment = TextAlignment.Right,
                    Margin = new Thickness(8, 0, 8, 0)
                };
                Grid.SetColumn(lineQuantity, 1);
                row.Children.Add(lineQuantity);
                var linePrice = new TextBox
                {
                    Text = line.UnitPrice.ToString(CultureInfo.InvariantCulture),
                    MinHeight = 30,
                    VerticalContentAlignment = VerticalAlignment.Center,
                    TextAlignment = TextAlignment.Right,
                    Margin = new Thickness(8, 0, 8, 0)
                };
                Grid.SetColumn(linePrice, 2);
                row.Children.Add(linePrice);
                var lineTotal = new TextBlock
                {
                    Text = (line.Quantity * line.UnitPrice).ToString("C2", CultureInfo.CurrentCulture),
                    VerticalAlignment = VerticalAlignment.Center,
                    HorizontalAlignment = HorizontalAlignment.Right,
                    Margin = new Thickness(8, 4, 8, 4)
                };
                Grid.SetColumn(lineTotal, 3);
                row.Children.Add(lineTotal);
                lineQuantity.TextChanged += (_, _) => UpdateLineValue(line.ProductId, lineQuantity, linePrice, lineTotal);
                linePrice.TextChanged += (_, _) => UpdateLineValue(line.ProductId, lineQuantity, linePrice, lineTotal);
                var remove = AddButton(row, "Remove", (_, _) =>
                {
                    invalidFields.Remove($"quantity:{line.ProductId}");
                    invalidFields.Remove($"price:{line.ProductId}");
                    var index = lines.ToList().FindIndex(item => item.ProductId == line.ProductId);
                    if (index >= 0)
                    {
                        lines.RemoveAt(index);
                    }
                    RefreshProductOptions();
                    RenderOrderLines();
                });
                remove.Margin = new Thickness(6, 0, 6, 0);
                Grid.SetColumn(remove, 4);
                usedProducts.Children.Add(row);
                usedProducts.Children.Add(CreateOrderSeparator(new Thickness(0, 2, 0, 2)));
            }
            totalText.Text = $"Order value: {lines.Sum(line => line.Quantity * line.UnitPrice).ToString("C2", CultureInfo.CurrentCulture)}";
            RefreshProductOptions();
        }

        addItemButton.Click += (_, _) =>
        {
            if (productCombo.SelectedItem is not ComboBoxItem { Tag: ProductInfo selectedProduct }
                || !int.TryParse(quantityInput.Text, NumberStyles.None, CultureInfo.InvariantCulture, out var count)
                || count <= 0
                || !decimal.TryParse(unitPrice.Text, NumberStyles.Number, CultureInfo.InvariantCulture, out var price)
                || price < 0
                || price > 999999999999.99m)
            {
                errorText.Text = "Choose a product and enter a positive quantity and valid unit value.";
                return;
            }
            lines.Add(new PurchaseOrderLineInput(selectedProduct.ProductId, count, price));
            quantityInput.Clear();
            unitPrice.Clear();
            errorText.Text = "";
            RenderOrderLines();
        };
        RenderOrderLines();

        var cancel = new Button { Content = "Cancel", Padding = new Thickness(12, 7, 12, 7), Margin = new Thickness(0, 0, 8, 0) };
        cancel.Click += (_, _) => dialog.Close();
        actions.Children.Add(cancel);
        var save = new Button { Content = current is null ? "Create order" : "Save order", Padding = new Thickness(12, 7, 12, 7) };
        actions.Children.Add(save);
        save.Click += async (_, _) =>
        {
            if (lines.Count == 0 || lines.Count > 100 || notes.Text.Length > 1000)
            {
                errorText.Text = "Add 1 to 100 unique products and keep notes under 1,000 characters.";
                return;
            }
            if (invalidFields.Count > 0)
            {
                errorText.Text = "Enter a positive quantity and a valid non-negative unit value for every product.";
                return;
            }
            save.IsEnabled = false;
            try
            {
                var organizationId = RequireOrganization().OrganizationId;
                if (current is null)
                {
                    await _apiClient.CreatePurchaseOrderAsync(organizationId, notes.Text.Trim(), lines.ToList());
                }
                else
                {
                    await _apiClient.UpdatePurchaseOrderAsync(organizationId, current.OrderId, notes.Text.Trim(), lines.ToList());
                }
                dialog.Close();
                await LoadOrdersPageAsync();
            }
            catch (StockWiseApiException error)
            {
                errorText.Text = error.Message;
            }
            finally
            {
                save.IsEnabled = true;
            }
        };
        dialog.ShowDialog();
    }

    private async Task ReceiveOrderItemsAsync(
        PurchaseOrderInfo order,
        PurchaseOrderItemInfo item,
        string quantityText,
        TextBlock error,
        Button receiveButton)
    {
        if (_apiClient is null)
        {
            return;
        }
        if (!int.TryParse(quantityText, NumberStyles.None, CultureInfo.InvariantCulture, out var count)
            || count <= 0
            || count > item.QuantityRemaining)
        {
            error.Text = $"Enter a whole quantity from 1 to {item.QuantityRemaining}.";
            error.Visibility = Visibility.Visible;
            return;
        }
        error.Visibility = Visibility.Collapsed;
        receiveButton.IsEnabled = false;
        try
        {
            await _apiClient.ReceivePurchaseOrderItemAsync(
                RequireOrganization().OrganizationId, order.OrderId, item.ItemId, count);
            await ReloadWorkspaceDataAsync();
            await LoadOrdersPageAsync();
        }
        catch (StockWiseApiException exception)
        {
            error.Text = exception.Message;
            error.Visibility = Visibility.Visible;
        }
        finally
        {
            receiveButton.IsEnabled = true;
        }
    }

    private async Task DeleteOrderAsync(PurchaseOrderInfo order)
    {
        if (_apiClient is null)
        {
            return;
        }
        if (MessageBox.Show(this, $"Delete order #{order.OrderNumber}? Its activity remains in history.",
                "Delete order", MessageBoxButton.YesNo, MessageBoxImage.Warning) != MessageBoxResult.Yes)
        {
            return;
        }
        try
        {
            await _apiClient.DeletePurchaseOrderAsync(RequireOrganization().OrganizationId, order.OrderId);
            await LoadOrdersPageAsync();
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(error.Message);
        }
    }

    private async Task ShowOrderHistoryAsync()
    {
        if (_apiClient is null)
        {
            return;
        }
        IReadOnlyList<PurchaseOrderHistoryInfo> history;
        try
        {
            history = await _apiClient.GetPurchaseOrderHistoryAsync(
                RequireOrganization().OrganizationId);
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus($"Could not load order history: {error.Message}");
            return;
        }

        var dialog = new Window
        {
            Title = "Order history",
            Owner = this,
            Width = 820,
            Height = 680,
            MinWidth = 640,
            MinHeight = 500,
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
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled
        });
        dialog.Content = panel;

        body.Children.Add(new TextBlock
        {
            Text = "Order history",
            FontSize = 21,
            FontWeight = FontWeights.SemiBold
        });
        body.Children.Add(new TextBlock
        {
            Text = "Created, edited, received, and deleted orders for this organization.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            FontSize = 11,
            Margin = new Thickness(0, 4, 0, 14)
        });
        var monthStarts = Enumerable.Range(0, 120)
            .Select(offset => new DateTime(DateTime.Today.Year, DateTime.Today.Month, 1).AddMonths(-offset))
            .ToList();
        var filters = new WrapPanel { Margin = new Thickness(0, 0, 0, 8) };
        body.Children.Add(filters);
        filters.Children.Add(new TextBlock
        {
            Text = "Month",
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(0, 0, 6, 8)
        });
        var monthPicker = new ComboBox
        {
            Width = 170,
            Margin = new Thickness(0, 0, 12, 8),
            ItemsSource = monthStarts.Select(month => month.ToString("MMMM yyyy", CultureInfo.CurrentCulture)).ToList(),
            SelectedIndex = 0
        };
        filters.Children.Add(monthPicker);
        filters.Children.Add(new TextBlock
        {
            Text = "Day (optional)",
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(0, 0, 6, 8)
        });
        var dayPicker = new DatePicker
        {
            Width = 155,
            Margin = new Thickness(0, 0, 8, 8)
        };
        filters.Children.Add(dayPicker);
        var clearDayButton = new Button
        {
            Content = "Clear day",
            Padding = new Thickness(9, 5, 9, 5),
            Margin = new Thickness(0, 0, 8, 8),
            Visibility = Visibility.Collapsed
        };
        filters.Children.Add(clearDayButton);
        var countText = new TextBlock
        {
            VerticalAlignment = VerticalAlignment.Center,
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 0, 0, 8)
        };
        filters.Children.Add(countText);
        var limitNotice = new TextBlock
        {
            Text = "Showing the latest 500 order events. Older activity may not appear in this history view.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 0, 0, 8),
            Visibility = history.Count >= 500 ? Visibility.Visible : Visibility.Collapsed
        };
        body.Children.Add(limitNotice);
        var emptyText = new TextBlock
        {
            Text = history.Count >= 500
                ? "No order activity for this date range in the latest 500 events."
                : "No order activity for this date range.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 16, 0, 16),
            Visibility = Visibility.Collapsed
        };
        body.Children.Add(emptyText);
        var eventRows = new StackPanel();
        body.Children.Add(eventRows);

        DateTime ToLocalTime(string value) =>
            DateTimeOffset.TryParse(value, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal, out var timestamp)
                ? timestamp.LocalDateTime
                : DateTime.MinValue;

        string DetailValue(JsonElement? details, string property, string fallback = "")
        {
            if (details is JsonElement element
                && element.ValueKind == JsonValueKind.Object
                && element.TryGetProperty(property, out var value))
            {
                return value.ValueKind == JsonValueKind.String
                    ? value.GetString() ?? fallback
                    : value.ToString();
            }
            return fallback;
        }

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
                .Select(item => (Event: item, Date: ToLocalTime(item.CreatedAt)))
                .Where(item => item.Date != DateTime.MinValue
                    && item.Date.Year == month.Year
                    && item.Date.Month == month.Month
                    && (!dayPicker.SelectedDate.HasValue || item.Date.Date == dayPicker.SelectedDate.Value.Date))
                .OrderByDescending(item => item.Date)
                .ToList();
            countText.Text = $"{filtered.Count:N0} {(filtered.Count == 1 ? "event" : "events")}";
            emptyText.Visibility = filtered.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
            eventRows.Visibility = filtered.Count == 0 ? Visibility.Collapsed : Visibility.Visible;
            eventRows.Children.Clear();
            foreach (var item in filtered)
            {
                var orderEvent = item.Event;
                var eventType = orderEvent.EventType.ToLowerInvariant();
                var label = eventType switch
                {
                    "created" => "Order created",
                    "updated" => "Order edited",
                    "received" => "Delivery received",
                    "deleted" => "Order deleted",
                    _ => orderEvent.EventType
                };
                var content = new StackPanel();
                var heading = new Grid();
                heading.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                heading.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                var title = new StackPanel { Orientation = Orientation.Horizontal };
                title.Children.Add(new TextBlock
                {
                    Text = $"Order #{orderEvent.OrderNumber}",
                    FontWeight = FontWeights.SemiBold
                });
                title.Children.Add(new TextBlock
                {
                    Text = label,
                    Foreground = System.Windows.Media.Brushes.LightGray,
                    Margin = new Thickness(10, 0, 0, 0)
                });
                heading.Children.Add(title);
                var dateAndActor = new TextBlock
                {
                    Text = $"{item.Date.ToString("g", CultureInfo.CurrentCulture)} · {orderEvent.ActorEmail}",
                    Foreground = System.Windows.Media.Brushes.LightGray,
                    FontSize = 10,
                    HorizontalAlignment = HorizontalAlignment.Right,
                    VerticalAlignment = VerticalAlignment.Center
                };
                Grid.SetColumn(dateAndActor, 1);
                heading.Children.Add(dateAndActor);
                content.Children.Add(heading);

                if (eventType == "received")
                {
                    content.Children.Add(new TextBlock
                    {
                        Text = $"Received {DetailValue(orderEvent.Details, "quantity_received", "0")} units for {DetailValue(orderEvent.Details, "product_name", "a product")}.",
                        Margin = new Thickness(0, 6, 0, 0),
                        TextWrapping = TextWrapping.Wrap
                    });
                }
                else if (eventType is "created" or "updated"
                    && orderEvent.Details is JsonElement details
                    && details.ValueKind == JsonValueKind.Object
                    && details.TryGetProperty("items", out var items)
                    && items.ValueKind == JsonValueKind.Array)
                {
                    foreach (var orderItem in items.EnumerateArray().Take(8))
                    {
                        var productName = DetailValue(orderItem, "product_name",
                            DetailValue(orderItem, "sku", "Product"));
                        var quantity = DetailValue(orderItem, "quantity_ordered", "0");
                        content.Children.Add(new TextBlock
                        {
                            Text = $"• {productName} × {quantity}",
                            Foreground = System.Windows.Media.Brushes.LightGray,
                            FontSize = 10,
                            Margin = new Thickness(8, 4, 0, 0)
                        });
                    }
                    if (items.GetArrayLength() > 8)
                    {
                        content.Children.Add(new TextBlock
                        {
                            Text = $"And {items.GetArrayLength() - 8} more products",
                            Foreground = System.Windows.Media.Brushes.LightGray,
                            FontSize = 10,
                            Margin = new Thickness(8, 4, 0, 0)
                        });
                    }
                }
                else if (eventType == "deleted")
                {
                    content.Children.Add(new TextBlock
                    {
                        Text = "This order was removed from the active list and retained in history.",
                        Foreground = System.Windows.Media.Brushes.LightGray,
                        TextWrapping = TextWrapping.Wrap,
                        Margin = new Thickness(0, 6, 0, 0)
                    });
                }

                eventRows.Children.Add(new Border
                {
                    Background = (System.Windows.Media.Brush)Application.Current.FindResource("SurfaceBrush"),
                    BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
                    BorderThickness = new Thickness(1),
                    Padding = new Thickness(12, 9, 12, 9),
                    Margin = new Thickness(0, 0, 0, 8),
                    Child = content
                });
            }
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
}
