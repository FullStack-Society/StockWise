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

    private async Task LoadSalesPageAsync()
    {
        if (_apiClient is not null)
        {
            try
            {
                var movements = await _apiClient.GetInventoryMovementsAsync(
                    RequireOrganization().OrganizationId);
                _recentSales = movements
                    .Where(movement =>
                        movement.TransactionType.Equals("OUT", StringComparison.OrdinalIgnoreCase)
                        && movement.Remarks?.StartsWith("Sale ", StringComparison.OrdinalIgnoreCase) == true)
                    .Take(10)
                    .ToList();
            }
            catch (StockWiseApiException error)
            {
                _recentSales = [];
                SetWorkspaceStatus($"Sales loaded, but recent sales are unavailable: {error.Message}");
            }
        }
        BuildSalesPage();
    }

    private void BuildSalesPage()
    {
        var root = BeginPage(
            SalesPage,
            "Sales",
            "Scan or search inventory, collect payment, then record the sale. Card and QR payments are confirmed outside StockWise.");
        var salesEyebrow = new Grid { Margin = new Thickness(0, 0, 0, 8) };
        salesEyebrow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        salesEyebrow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        salesEyebrow.Children.Add(new TextBlock
        {
            Text = "POINT OF SALE",
            Foreground = (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush"),
            FontSize = 10,
            FontWeight = FontWeights.Bold,
            VerticalAlignment = VerticalAlignment.Center
        });
        var headerCount = new TextBlock
        {
            Text = "0 items",
            Foreground = System.Windows.Media.Brushes.LightGray,
            FontSize = 11,
            VerticalAlignment = VerticalAlignment.Center
        };
        Grid.SetColumn(headerCount, 1);
        salesEyebrow.Children.Add(headerCount);
        root.Children.Insert(0, salesEyebrow);
        var columns = new Grid { HorizontalAlignment = HorizontalAlignment.Stretch };
        columns.SetBinding(FrameworkElement.WidthProperty, new Binding(nameof(FrameworkElement.ActualWidth))
        {
            Source = SalesPage
        });
        columns.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1.4, GridUnitType.Star) });
        columns.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(0.8, GridUnitType.Star), MinWidth = 310 });
        root.Children.Add(columns);

        var productsPanel = new Grid();
        productsPanel.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        productsPanel.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
        var productsCard = CreateWorkspaceCard(productsPanel, new Thickness(0, 0, 8, 0));
        Grid.SetColumn(productsCard, 0);
        columns.Children.Add(productsCard);

        var catalogToolbar = new Grid { Margin = new Thickness(0, 0, 0, 10) };
        catalogToolbar.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        catalogToolbar.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        productsPanel.Children.Add(catalogToolbar);
        var productSearch = new TextBox
        {
            Height = 38,
            Padding = new Thickness(32, 0, 8, 0),
            ToolTip = "Search product name, SKU, or scan a UPC",
            VerticalContentAlignment = VerticalAlignment.Center
        };
        var searchField = new Grid { Margin = new Thickness(0, 0, 8, 0) };
        searchField.Children.Add(productSearch);
        var searchPlaceholder = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Margin = new Thickness(12, 0, 8, 0),
            VerticalAlignment = VerticalAlignment.Center,
            IsHitTestVisible = false
        };
        searchPlaceholder.Children.Add(new TextBlock
        {
            Text = "\uE721",
            FontFamily = new System.Windows.Media.FontFamily("Segoe MDL2 Assets"),
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 0, 8, 0)
        });
        searchPlaceholder.Children.Add(new TextBlock
        {
            Text = "Search product, SKU, or UPC",
            Foreground = System.Windows.Media.Brushes.LightGray,
            FontSize = 11
        });
        searchField.Children.Add(searchPlaceholder);
        catalogToolbar.Children.Add(searchField);
        var scanButton = new Button
        {
            Content = new StackPanel
            {
                Orientation = Orientation.Horizontal,
                Children =
                {
                    new TextBlock
                    {
                        Text = "\uE722",
                        FontFamily = new System.Windows.Media.FontFamily("Segoe MDL2 Assets"),
                        Margin = new Thickness(0, 0, 7, 0)
                    },
                    new TextBlock { Text = "Scan UPC" }
                }
            },
            Padding = new Thickness(11, 0, 11, 0),
            MinHeight = 38,
            HorizontalContentAlignment = HorizontalAlignment.Center,
            ToolTip = "Use a USB barcode scanner or enter a UPC"
        };
        Grid.SetColumn(scanButton, 1);
        catalogToolbar.Children.Add(scanButton);

        var catalogRows = new StackPanel
        {
            HorizontalAlignment = HorizontalAlignment.Stretch
        };
        var catalogScroll = new ScrollViewer
        {
            Content = catalogRows,
            MinHeight = 72,
            MaxHeight = 460,
            HorizontalAlignment = HorizontalAlignment.Stretch,
            HorizontalContentAlignment = HorizontalAlignment.Stretch,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled
        };
        Grid.SetRow(catalogScroll, 1);
        void SizeCatalogRows()
        {
            var width = productsCard.ActualWidth
                - productsCard.Padding.Left
                - productsCard.Padding.Right
                - productsCard.BorderThickness.Left
                - productsCard.BorderThickness.Right;
            if (width <= 0)
            {
                return;
            }

            catalogScroll.Width = width;
            catalogRows.Width = width;
            foreach (var row in catalogRows.Children.OfType<Button>())
            {
                row.Width = width;
            }
        }
        productsCard.SizeChanged += (_, _) => SizeCatalogRows();
        productsCard.Loaded += (_, _) => SizeCatalogRows();
        productsPanel.Children.Add(catalogScroll);
        var available = _products.Where(product => product.Quantity > 0).ToList();

        var cartPanel = new StackPanel();
        var cartCard = CreateWorkspaceCard(cartPanel, new Thickness(8, 0, 0, 0));
        Grid.SetColumn(cartCard, 1);
        columns.Children.Add(cartCard);

        var cartHeader = new Grid { Margin = new Thickness(0, 0, 0, 10) };
        cartHeader.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        cartHeader.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        cartPanel.Children.Add(cartHeader);
        var heading = new StackPanel();
        heading.Children.Add(new TextBlock
        {
            Text = "Current sale",
            FontSize = 16,
            FontWeight = FontWeights.SemiBold
        });
        var cartCount = new TextBlock
        {
            Foreground = System.Windows.Media.Brushes.LightGray,
            FontSize = 10
        };
        heading.Children.Add(cartCount);
        cartHeader.Children.Add(heading);
        var cartRows = new StackPanel();
        var cartScroll = new ScrollViewer
        {
            Content = cartRows,
            MinHeight = 90,
            MaxHeight = 260,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled
        };
        cartPanel.Children.Add(cartScroll);

        var clearButton = new Button
        {
            Content = "Clear",
            Padding = new Thickness(10, 5, 10, 5),
            VerticalAlignment = VerticalAlignment.Top
        };
        Grid.SetColumn(clearButton, 1);
        cartHeader.Children.Add(clearButton);

        var totalText = new TextBlock
        {
            FontSize = 24,
            FontWeight = FontWeights.Bold,
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 12, 0, 12)
        };
        var checkoutActions = new StackPanel();
        cartPanel.Children.Add(new TextBlock
        {
            Text = "Payment method",
            FontSize = 11,
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 8, 0, 4)
        });
        var payment = new ComboBox
        {
            ItemsSource = new[] { "Cash", "Card · confirm on terminal", "QR / e-wallet · confirm in provider app" },
            SelectedIndex = 0,
            MinHeight = 38
        };
        cartPanel.Children.Add(payment);
        var paymentNote = new TextBlock
        {
            TextWrapping = TextWrapping.Wrap,
            Foreground = System.Windows.Media.Brushes.LightGray,
            FontSize = 10,
            Margin = new Thickness(0, 8, 0, 0)
        };
        cartPanel.Children.Add(paymentNote);
        cartPanel.Children.Add(new Border
        {
            BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
            BorderThickness = new Thickness(0, 1, 0, 0),
            Margin = new Thickness(0, 12, 0, 0)
        });
        cartPanel.Children.Add(new TextBlock
        {
            Text = "Total",
            FontSize = 11,
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 10, 0, 0)
        });
        cartPanel.Children.Add(totalText);

        cartPanel.Children.Add(checkoutActions);
        var completeButton = new Button
        {
            Content = "Complete cash sale",
            Style = (Style)Application.Current.FindResource("PrimaryButton"),
            MinHeight = 42,
            HorizontalContentAlignment = HorizontalAlignment.Center
        };
        checkoutActions.Children.Add(completeButton);
        var stockNote = new TextBlock
        {
            Text = "Completing a sale immediately deducts the sold quantities from inventory.",
            FontSize = 9,
            Foreground = System.Windows.Media.Brushes.LightGray,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 8, 0, 0)
        };
        checkoutActions.Children.Add(stockNote);
        var canManageMerchantQr =
            RequireOrganization().Role.Equals("owner", StringComparison.OrdinalIgnoreCase)
            || RequireOrganization().Role.Equals("manager", StringComparison.OrdinalIgnoreCase);
        var qrActions = new WrapPanel
        {
            Margin = new Thickness(0, 8, 0, 0),
            Visibility = Visibility.Collapsed
        };
        cartPanel.Children.Add(qrActions);
        if (canManageMerchantQr)
        {
            AddButton(qrActions, "Set payment QR", async (_, _) => await UploadMerchantQrAsync());
            AddButton(qrActions, "Check payment QR", async (_, _) => await CheckMerchantQrAsync());
        }

        void RenderCart()
        {
            cartRows.Children.Clear();
            var count = _saleCart.Sum(item => item.Quantity);
            headerCount.Text = $"{count} {(count == 1 ? "item" : "items")}";
            cartCount.Text = $"{_saleCart.Count} {(_saleCart.Count == 1 ? "product line" : "product lines")} · {count} {(count == 1 ? "item" : "items")}";
            if (_saleCart.Count == 0)
            {
                cartRows.Children.Add(new TextBlock
                {
                    Text = "Choose products from the catalog to start a sale.",
                    Foreground = System.Windows.Media.Brushes.LightGray,
                    TextWrapping = TextWrapping.Wrap,
                    Margin = new Thickness(0, 10, 0, 14)
                });
            }
            foreach (var item in _saleCart.ToList())
            {
                var line = new Grid { Margin = new Thickness(0, 5, 0, 5) };
                line.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                line.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                line.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                var itemDetails = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
                itemDetails.Children.Add(new TextBlock
                {
                    Text = item.Product.ProductName,
                    FontWeight = FontWeights.SemiBold,
                    TextTrimming = TextTrimming.CharacterEllipsis
                });
                itemDetails.Children.Add(new TextBlock
                {
                    Text = $"{item.Product.Price.ToString("C2", CultureInfo.CurrentCulture)} each",
                    FontSize = 10,
                    Foreground = System.Windows.Media.Brushes.LightGray
                });
                line.Children.Add(itemDetails);

                var quantityControls = new StackPanel
                {
                    Orientation = Orientation.Horizontal,
                    VerticalAlignment = VerticalAlignment.Center,
                    Margin = new Thickness(8, 0, 8, 0)
                };
                var removeOne = new Button { Content = "−", Width = 25, Height = 25, Padding = new Thickness(0) };
                removeOne.Click += (_, _) =>
                {
                    if (item.Quantity <= 1) _saleCart.Remove(item);
                    else item.Quantity--;
                    RenderCart();
                };
                quantityControls.Children.Add(removeOne);
                quantityControls.Children.Add(new TextBlock
                {
                    Text = item.Quantity.ToString(CultureInfo.InvariantCulture),
                    MinWidth = 24,
                    TextAlignment = TextAlignment.Center,
                    VerticalAlignment = VerticalAlignment.Center
                });
                var addOne = new Button
                {
                    Content = "+",
                    Width = 25,
                    Height = 25,
                    Padding = new Thickness(0),
                    IsEnabled = item.Quantity < item.Product.Quantity
                };
                addOne.Click += (_, _) =>
                {
                    if (item.Quantity < item.Product.Quantity)
                    {
                        item.Quantity++;
                        RenderCart();
                    }
                };
                quantityControls.Children.Add(addOne);
                Grid.SetColumn(quantityControls, 1);
                line.Children.Add(quantityControls);

                var lineTotal = new TextBlock
                {
                    Text = item.Total.ToString("C2", CultureInfo.CurrentCulture),
                    FontWeight = FontWeights.SemiBold,
                    VerticalAlignment = VerticalAlignment.Center,
                    HorizontalAlignment = HorizontalAlignment.Right,
                    MinWidth = 76
                };
                Grid.SetColumn(lineTotal, 2);
                line.Children.Add(lineTotal);
                cartRows.Children.Add(line);
                cartRows.Children.Add(new Border
                {
                    BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
                    BorderThickness = new Thickness(0, 0, 0, 1)
                });
            }

            var total = _saleCart.Sum(item => item.Total);
            totalText.Text = total.ToString("C2", CultureInfo.CurrentCulture);
            clearButton.IsEnabled = _saleCart.Count > 0;
            completeButton.IsEnabled = _saleCart.Count > 0;
            var selectedPayment = payment.SelectedIndex;
            qrActions.Visibility = canManageMerchantQr && selectedPayment == 2
                ? Visibility.Visible
                : Visibility.Collapsed;
            paymentNote.Text = selectedPayment switch
            {
                1 => "StockWise does not process or verify card payments. Confirm the payment on your terminal before recording this sale and deducting stock.",
                2 => "StockWise does not process or verify QR payments. Confirm receipt in your provider app before recording the sale and deducting stock.",
                _ => ""
            };
            completeButton.Content = selectedPayment switch
            {
                1 => "Record confirmed card payment",
                2 => "Open QR payment window",
                _ => "Complete cash sale"
            };
        }

        void AddProduct(ProductInfo product)
        {
            if (product.Quantity <= 0)
            {
                SetWorkspaceStatus("This product is out of stock.");
                return;
            }
            var existing = _saleCart.FirstOrDefault(item => item.Product.ProductId == product.ProductId);
            if (existing is not null)
            {
                if (existing.Quantity >= product.Quantity)
                {
                    SetWorkspaceStatus("The cart quantity cannot exceed available stock.");
                    return;
                }
                existing.Quantity++;
            }
            else
            {
                _saleCart.Add(new SaleCartItem(product));
            }
            RenderCart();
        }

        void RenderCatalog()
        {
            catalogRows.Children.Clear();
            var query = productSearch.Text.Trim();
            var matches = available.Where(product =>
                    query.Length == 0
                    || product.ProductName.Contains(query, StringComparison.OrdinalIgnoreCase)
                    || product.Sku.Contains(query, StringComparison.OrdinalIgnoreCase)
                    || (product.Upc?.Contains(query, StringComparison.OrdinalIgnoreCase) ?? false))
                .Take(40)
                .ToList();
            foreach (var product in matches)
            {
                var rowContent = new Grid
                {
                    MinHeight = 42,
                    HorizontalAlignment = HorizontalAlignment.Stretch
                };
                rowContent.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(42) });
                rowContent.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                rowContent.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                rowContent.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(32) });
                rowContent.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(24) });
                var icon = new Border
                {
                    Width = 34,
                    Height = 34,
                    Background = (System.Windows.Media.Brush)Application.Current.FindResource("AccentSoftBrush"),
                    Child = new TextBlock
                    {
                        Text = "\uE7BF",
                        FontFamily = new System.Windows.Media.FontFamily("Segoe MDL2 Assets"),
                        Foreground = (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush"),
                        FontSize = 17,
                        HorizontalAlignment = HorizontalAlignment.Center,
                        VerticalAlignment = VerticalAlignment.Center
                    }
                };
                Grid.SetColumn(icon, 0);
                rowContent.Children.Add(icon);
                var details = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
                details.Children.Add(new TextBlock
                {
                    Text = product.ProductName,
                    FontWeight = FontWeights.SemiBold,
                    TextTrimming = TextTrimming.CharacterEllipsis
                });
                details.Children.Add(new TextBlock
                {
                    Text = $"{product.Sku} · {product.Quantity} available",
                    FontSize = 10,
                    Foreground = System.Windows.Media.Brushes.LightGray
                });
                Grid.SetColumn(details, 1);
                rowContent.Children.Add(details);
                var price = new TextBlock
                {
                    Text = product.Price.ToString("C2", CultureInfo.CurrentCulture),
                    FontWeight = FontWeights.SemiBold,
                    VerticalAlignment = VerticalAlignment.Center,
                    HorizontalAlignment = HorizontalAlignment.Right,
                    Margin = new Thickness(12, 0, 8, 0)
                };
                Grid.SetColumn(price, 2);
                rowContent.Children.Add(price);
                var plus = new TextBlock
                {
                    Text = "+",
                    Foreground = (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush"),
                    FontSize = 21,
                    HorizontalAlignment = HorizontalAlignment.Center,
                    VerticalAlignment = VerticalAlignment.Center
                };
                Grid.SetColumn(plus, 3);
                rowContent.Children.Add(plus);
                var barcode = new TextBlock
                {
                    Text = "\u25A5",
                    Foreground = System.Windows.Media.Brushes.LightGray,
                    FontSize = 14,
                    HorizontalAlignment = HorizontalAlignment.Center,
                    VerticalAlignment = VerticalAlignment.Center,
                    ToolTip = "Scan or search this product by SKU or UPC"
                };
                Grid.SetColumn(barcode, 4);
                rowContent.Children.Add(barcode);
                var rowSurface = new Border
                {
                    BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
                    BorderThickness = new Thickness(1),
                    Background = new System.Windows.Media.SolidColorBrush(
                        System.Windows.Media.Color.FromArgb(24, 224, 122, 46)),
                    Padding = new Thickness(8),
                    HorizontalAlignment = HorizontalAlignment.Stretch,
                    Child = rowContent
                };
                var productButton = new Button
                {
                    Content = rowSurface,
                    HorizontalAlignment = HorizontalAlignment.Stretch,
                    HorizontalContentAlignment = HorizontalAlignment.Stretch,
                    Padding = new Thickness(0),
                    Margin = new Thickness(0, 0, 0, 6),
                    BorderThickness = new Thickness(0),
                    Background = System.Windows.Media.Brushes.Transparent,
                    MinHeight = 60
                };
                productButton.Click += (_, _) => AddProduct(product);
                catalogRows.Children.Add(productButton);
            }
            SizeCatalogRows();
            if (matches.Count == 0)
            {
                catalogRows.Children.Add(new TextBlock
                {
                    Text = "No in-stock products match that search.",
                    Foreground = System.Windows.Media.Brushes.LightGray,
                    Margin = new Thickness(8, 16, 8, 8)
                });
            }
        }

        void AddScannedProduct(string code)
        {
            var term = code.Trim();
            var product = available.FirstOrDefault(item =>
                item.Sku.Equals(term, StringComparison.OrdinalIgnoreCase)
                || string.Equals(item.Upc, term, StringComparison.OrdinalIgnoreCase));
            if (product is null)
            {
                SetWorkspaceStatus("No in-stock product matches that SKU or UPC.");
                return;
            }
            AddProduct(product);
            productSearch.Clear();
        }

        productSearch.TextChanged += (_, _) =>
        {
            searchPlaceholder.Visibility = productSearch.Text.Length == 0
                ? Visibility.Visible
                : Visibility.Collapsed;
            RenderCatalog();
        };
        productSearch.GotKeyboardFocus += (_, _) =>
        {
            searchPlaceholder.Visibility = Visibility.Collapsed;
        };
        productSearch.LostKeyboardFocus += (_, _) =>
        {
            searchPlaceholder.Visibility = productSearch.Text.Length == 0
                ? Visibility.Visible
                : Visibility.Collapsed;
        };
        productSearch.KeyDown += (_, args) =>
        {
            if (args.Key == System.Windows.Input.Key.Enter)
            {
                AddScannedProduct(productSearch.Text);
                args.Handled = true;
            }
        };
        scanButton.Click += (_, _) =>
        {
            var code = PromptText("Scan UPC", "Scan with a USB barcode scanner or enter the product SKU / UPC:");
            if (!string.IsNullOrWhiteSpace(code)) AddScannedProduct(code);
        };
        clearButton.Click += (_, _) =>
        {
            _saleCart.Clear();
            RenderCart();
        };
        payment.SelectionChanged += (_, _) => RenderCart();
        completeButton.Click += async (_, _) =>
        {
            if (_apiClient is null || _saleCart.Count == 0)
            {
                SetWorkspaceStatus("Add at least one product to the sale.");
                return;
            }
            try
            {
                var method = payment.SelectedIndex switch
                {
                    1 => "card",
                    2 => "qr",
                    _ => "cash"
                };
                if (method == "card"
                    && MessageBox.Show(
                        this,
                        "Complete the card payment using your payment terminal before recording this sale. Has the payment been approved?",
                        "Confirm card payment",
                        MessageBoxButton.YesNo,
                        MessageBoxImage.Question) != MessageBoxResult.Yes)
                {
                    return;
                }
                if (method == "qr")
                {
                    var qrImage = await _apiClient.GetMerchantQrAsync(RequireOrganization().OrganizationId);
                    if (!ShowPaymentQr(qrImage)
                        || MessageBox.Show(
                            this,
                            "Has the customer completed the QR payment?",
                            "Confirm QR payment",
                            MessageBoxButton.YesNo,
                            MessageBoxImage.Question) != MessageBoxResult.Yes)
                    {
                        return;
                    }
                }
                completeButton.IsEnabled = false;
                await _apiClient.CheckoutSaleAsync(
                    RequireOrganization().OrganizationId,
                    Guid.NewGuid().ToString(),
                    method,
                    _saleCart.Select(item => new SaleLineInput(item.Product.ProductId, item.Quantity)).ToList());
                _saleCart.Clear();
                await ReloadWorkspaceDataAsync();
                SetWorkspaceStatus("Sale completed and inventory updated.");
                await LoadSalesPageAsync();
            }
            catch (StockWiseApiException error)
            {
                completeButton.IsEnabled = true;
                SetWorkspaceStatus(error.Message);
            }
        };

        var recentPanel = new StackPanel();
        recentPanel.Children.Add(new TextBlock
        {
            Text = "Recently sold",
            FontSize = 15,
            FontWeight = FontWeights.SemiBold
        });
        recentPanel.Children.Add(new TextBlock
        {
            Text = "Latest recorded sales",
            FontSize = 10,
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 3, 0, 8)
        });
        if (_recentSales.Count == 0)
        {
            recentPanel.Children.Add(new TextBlock
            {
                Text = "Completed sales will appear here.",
                Foreground = System.Windows.Media.Brushes.LightGray,
                FontSize = 11,
                Margin = new Thickness(0, 6, 0, 2)
            });
        }
        foreach (var sale in _recentSales)
        {
            var saleRow = new Grid { Margin = new Thickness(0, 5, 0, 5) };
            saleRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            saleRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            saleRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(48) });
            var saleDetails = new StackPanel();
            saleDetails.Children.Add(new TextBlock
            {
                Text = sale.ProductName,
                FontSize = 11,
                FontWeight = FontWeights.SemiBold,
                TextTrimming = TextTrimming.CharacterEllipsis
            });
            var date = DateTime.TryParse(
                sale.OccurredAt,
                CultureInfo.InvariantCulture,
                DateTimeStyles.AssumeUniversal,
                out var occurredAt)
                ? occurredAt.ToLocalTime().ToString("g", CultureInfo.CurrentCulture)
                : sale.OccurredAt;
            saleDetails.Children.Add(new TextBlock
            {
                Text = $"{sale.Sku} · {date}",
                FontSize = 9,
                Foreground = System.Windows.Media.Brushes.LightGray
            });
            saleRow.Children.Add(saleDetails);
            var remarks = sale.Remarks ?? "";
            var paymentName = remarks.Contains("payment:qr", StringComparison.OrdinalIgnoreCase)
                ? "QR / e-wallet"
                : remarks.Contains("payment:card", StringComparison.OrdinalIgnoreCase)
                    ? "Card"
                    : "Cash";
            var paymentBadge = new Border
            {
                BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
                BorderThickness = new Thickness(1),
                Padding = new Thickness(6, 3, 6, 3),
                VerticalAlignment = VerticalAlignment.Center,
                Child = new TextBlock { Text = paymentName, FontSize = 9 }
            };
            Grid.SetColumn(paymentBadge, 1);
            saleRow.Children.Add(paymentBadge);
            var quantity = new TextBlock
            {
                Text = $"-{sale.Quantity:N0}",
                Foreground = System.Windows.Media.Brushes.OrangeRed,
                FontSize = 10,
                FontWeight = FontWeights.SemiBold,
                HorizontalAlignment = HorizontalAlignment.Right,
                VerticalAlignment = VerticalAlignment.Center
            };
            Grid.SetColumn(quantity, 2);
            saleRow.Children.Add(quantity);
            recentPanel.Children.Add(new Border
            {
                BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
                BorderThickness = new Thickness(0, 1, 0, 0),
                Padding = new Thickness(0, 6, 0, 0),
                Child = saleRow
            });
        }
        root.Children.Add(CreateWorkspaceCard(recentPanel, new Thickness(0, 16, 0, 0)));

        RenderCatalog();
        RenderCart();
    }

    private async Task UploadMerchantQrAsync()
    {
        if (_apiClient is null)
        {
            return;
        }
        var dialog = new OpenFileDialog
        {
            Filter = "Payment QR image|*.png;*.jpg;*.jpeg;*.webp",
            Title = "Choose merchant payment QR"
        };
        if (dialog.ShowDialog(this) != true)
        {
            return;
        }
        try
        {
            var info = new FileInfo(dialog.FileName);
            if (info.Length > 1_500_000)
            {
                SetWorkspaceStatus("Choose a PNG, JPEG, or WebP image smaller than 1.5 MB.");
                return;
            }
            var extension = info.Extension.ToLowerInvariant();
            var mime = extension switch
            {
                ".png" => "image/png",
                ".jpg" or ".jpeg" => "image/jpeg",
                ".webp" => "image/webp",
                _ => throw new InvalidOperationException("Choose a PNG, JPEG, or WebP image.")
            };
            var data = $"data:{mime};base64,{Convert.ToBase64String(await File.ReadAllBytesAsync(dialog.FileName))}";
            await _apiClient.SaveMerchantQrAsync(RequireOrganization().OrganizationId, data);
            SetWorkspaceStatus("Merchant payment QR saved.");
        }
        catch (Exception error) when (error is IOException or StockWiseApiException or InvalidOperationException)
        {
            SetWorkspaceStatus(error.Message);
        }
    }

    private async Task CheckMerchantQrAsync()
    {
        try
        {
            var imageData = await _apiClient!.GetMerchantQrAsync(RequireOrganization().OrganizationId);
            if (string.IsNullOrWhiteSpace(imageData))
            {
                SetWorkspaceStatus("No merchant payment QR is configured.");
                return;
            }
            ShowPaymentQr(imageData);
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(error.Message);
        }
    }

    private bool ShowPaymentQr(string? imageData)
    {
        if (string.IsNullOrWhiteSpace(imageData))
        {
            SetWorkspaceStatus("No merchant payment QR is configured. Ask an Owner or Manager to set it up.");
            return false;
        }

        var separator = imageData.IndexOf(',');
        if (separator < 0)
        {
            SetWorkspaceStatus("The configured merchant payment QR is invalid.");
            return false;
        }

        try
        {
            var bytes = Convert.FromBase64String(imageData[(separator + 1)..]);
            using var stream = new MemoryStream(bytes);
            var bitmap = new BitmapImage();
            bitmap.BeginInit();
            bitmap.CacheOption = BitmapCacheOption.OnLoad;
            bitmap.StreamSource = stream;
            bitmap.EndInit();
            bitmap.Freeze();

            var image = new Image
            {
                Source = bitmap,
                MaxWidth = 360,
                MaxHeight = 360,
                Stretch = System.Windows.Media.Stretch.Uniform,
                Margin = new Thickness(12)
            };
            var dialog = new Window
            {
                Title = "Merchant payment QR",
                Owner = this,
                Width = 420,
                Height = 460,
                ResizeMode = ResizeMode.NoResize,
                WindowStartupLocation = WindowStartupLocation.CenterOwner,
                Content = image
            };
            dialog.ShowDialog();
            return true;
        }
        catch (FormatException)
        {
            SetWorkspaceStatus("The configured merchant payment QR is invalid.");
            return false;
        }
        catch (NotSupportedException)
        {
            SetWorkspaceStatus("The configured payment QR image format is not supported.");
            return false;
        }
    }

    private sealed class SaleCartItem
    {
        public SaleCartItem(ProductInfo product) => Product = product;
        public ProductInfo Product { get; }
        public int Quantity { get; set; } = 1;
        public decimal Total => Product.Price * Quantity;
    }
}
