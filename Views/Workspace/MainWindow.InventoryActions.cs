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

    private async Task ShowProductDialogAsync(ProductInfo? current)
    {
        if (_apiClient is null)
        {
            return;
        }
        IReadOnlyList<CategoryInfo> categories;
        try
        {
            categories = await _apiClient.GetCategoriesAsync(RequireOrganization().OrganizationId);
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(error.Message);
            return;
        }

        var dialog = new Window
        {
            Title = current is null ? "Add product" : "Edit product",
            Owner = this,
            Width = 560,
            Height = 680,
            MinHeight = 580,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            ResizeMode = ResizeMode.CanResize
        };
        var content = new DockPanel { Margin = new Thickness(20) };
        var form = new StackPanel();
        var scroll = new ScrollViewer
        {
            Content = form,
            VerticalScrollBarVisibility = ScrollBarVisibility.Hidden,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled
        };
        DockPanel.SetDock(scroll, Dock.Top);
        content.Children.Add(scroll);
        var actions = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 12, 0, 0)
        };
        DockPanel.SetDock(actions, Dock.Bottom);
        content.Children.Add(actions);
        dialog.Content = content;

        form.Children.Add(new TextBlock
        {
            Text = current is null ? "Create a new product in your inventory." : "Update this product in your inventory.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 0, 0, 12)
        });
        void AddSectionHeading(string heading)
        {
            form.Children.Add(new TextBlock
            {
                Text = heading,
                FontSize = 10,
                FontWeight = FontWeights.SemiBold,
                Foreground = System.Windows.Media.Brushes.LightGray,
                Margin = new Thickness(0, 10, 0, 6)
            });
        }

        TextBox AddProductField(Panel parent, string label, string value = "", bool multiline = false)
        {
            var field = new StackPanel { Margin = new Thickness(0, 0, 8, 8) };
            field.Children.Add(new TextBlock
            {
                Text = label,
                FontSize = 10,
                FontWeight = FontWeights.SemiBold,
                Margin = new Thickness(0, 0, 0, 4)
            });
            var input = new TextBox
            {
                Text = value,
                Height = multiline ? 72 : 34,
                MinHeight = multiline ? 72 : 34,
                Padding = new Thickness(8, 5, 8, 5),
                AcceptsReturn = multiline,
                TextWrapping = multiline ? TextWrapping.Wrap : TextWrapping.NoWrap,
                VerticalContentAlignment = multiline ? VerticalAlignment.Top : VerticalAlignment.Center
            };
            field.Children.Add(input);
            parent.Children.Add(field);
            return input;
        }

        Grid CreateFieldGrid(int rows)
        {
            var grid = new Grid { Margin = new Thickness(0, 0, 0, 2) };
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            for (var index = 0; index < rows; index++)
            {
                grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            }
            return grid;
        }

        var productDetails = CreateFieldGrid(1);
        var name = AddProductField(productDetails, "PRODUCT NAME", current?.ProductName ?? "");
        Grid.SetColumn(name.Parent as UIElement, 0);
        Grid.SetColumnSpan(name.Parent as UIElement, 2);
        form.Children.Add(productDetails);

        AddSectionHeading("PRODUCT DETAILS");
        var categoryFields = CreateFieldGrid(1);
        var category = new ComboBox
        {
            ItemsSource = categories,
            DisplayMemberPath = nameof(CategoryInfo.CategoryName),
            SelectedValuePath = nameof(CategoryInfo.CategoryId),
            SelectedValue = current?.CategoryId,
            MinHeight = 34,
            Height = 34,
            Margin = new Thickness(0, 0, 8, 8)
        };
        var categoryField = new StackPanel { Margin = new Thickness(0, 0, 8, 8) };
        categoryField.Children.Add(new TextBlock
        {
            Text = "CATEGORY",
            FontSize = 10,
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 0, 0, 4)
        });
        categoryField.Children.Add(category);
        categoryFields.Children.Add(categoryField);
        var variant = AddProductField(categoryFields, "VARIANT (OPTIONAL)", current?.Variant ?? "");
        Grid.SetColumn(variant.Parent as UIElement, 1);
        form.Children.Add(categoryFields);
        var description = AddProductField(
            form,
            "DESCRIPTION (OPTIONAL)",
            current?.Description ?? "",
            multiline: true);

        AddSectionHeading("PRODUCT IDENTIFIERS");
        var identifierFields = CreateFieldGrid(1);
        var sku = AddProductField(identifierFields, "SKU", current?.Sku ?? "");
        var upc = AddProductField(identifierFields, "UPC-A BARCODE (OPTIONAL)", current?.Upc ?? "");
        Grid.SetColumn(upc.Parent as UIElement, 1);
        form.Children.Add(identifierFields);

        AddSectionHeading("PRICING AND STOCK");
        var stockFields = CreateFieldGrid(1);
        var price = AddProductField(
            stockFields,
            "SELLING PRICE (USD)",
            (current?.Price ?? 0).ToString("0.00", CultureInfo.InvariantCulture));
        var quantity = AddProductField(
            stockFields,
            "STARTING QUANTITY",
            (current?.Quantity ?? 0).ToString(CultureInfo.InvariantCulture));
        Grid.SetColumn(quantity.Parent as UIElement, 1);
        form.Children.Add(stockFields);
        var reorder = AddProductField(
            form,
            "REORDER WHEN QUANTITY REACHES",
            (current?.ReorderPoint ?? _inventoryDefaults?.DefaultReorderPoint ?? 50).ToString(CultureInfo.InvariantCulture));
        var errorText = new TextBlock { Foreground = System.Windows.Media.Brushes.OrangeRed, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 8, 0, 0) };
        form.Children.Add(errorText);
        var cancel = new Button { Content = "Cancel", Padding = new Thickness(12, 7, 12, 7), Margin = new Thickness(0, 0, 8, 0) };
        cancel.Click += (_, _) => dialog.Close();
        actions.Children.Add(cancel);
        var save = new Button { Content = current is null ? "Create product" : "Save changes", Padding = new Thickness(12, 7, 12, 7) };
        actions.Children.Add(save);
        save.Click += async (_, _) =>
        {
            if (string.IsNullOrWhiteSpace(name.Text) || string.IsNullOrWhiteSpace(sku.Text)
                || !decimal.TryParse(price.Text, NumberStyles.Number, CultureInfo.InvariantCulture, out var parsedPrice)
                || parsedPrice < 0
                || !int.TryParse(quantity.Text, NumberStyles.None, CultureInfo.InvariantCulture, out var parsedQuantity)
                || parsedQuantity < 0
                || !int.TryParse(reorder.Text, NumberStyles.None, CultureInfo.InvariantCulture, out var parsedReorder)
                || parsedReorder < 0)
            {
                errorText.Text = "Enter a product name, SKU, non-negative price, and whole-number quantities.";
                return;
            }
            if (name.Text.Trim().Length > 200 || sku.Text.Trim().Length > 100
                || description.Text.Length > 2000 || variant.Text.Length > 200
                || upc.Text.Trim().Length > 12)
            {
                errorText.Text = "One or more fields exceed the allowed length.";
                return;
            }
            var product = new ProductInfo
            {
                ProductId = current?.ProductId ?? 0,
                ProductName = name.Text.Trim(),
                Sku = sku.Text.Trim(),
                Upc = string.IsNullOrWhiteSpace(upc.Text) ? null : upc.Text.Trim(),
                CategoryId = category.SelectedValue is int selectedCategory ? selectedCategory : null,
                CategoryName = (category.SelectedItem as CategoryInfo)?.CategoryName,
                Description = string.IsNullOrWhiteSpace(description.Text) ? null : description.Text.Trim(),
                Variant = string.IsNullOrWhiteSpace(variant.Text) ? null : variant.Text.Trim(),
                Price = parsedPrice,
                Quantity = parsedQuantity,
                ReorderPoint = parsedReorder
            };
            save.IsEnabled = false;
            try
            {
                var organizationId = RequireOrganization().OrganizationId;
                if (current is null)
                {
                    await _apiClient.CreateProductAsync(organizationId, product);
                }
                else
                {
                    await _apiClient.UpdateProductAsync(organizationId, product);
                }
                dialog.Close();
                await ReloadWorkspaceDataAsync();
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

    private async Task DeleteProductAsync(ProductInfo product)
    {
        if (_apiClient is null
            || MessageBox.Show(
                this,
                $"Delete {product.ProductName} ({product.Sku})?",
                "Delete product",
                MessageBoxButton.YesNo,
                MessageBoxImage.Warning) != MessageBoxResult.Yes)
        {
            return;
        }
        try
        {
            await _apiClient.DeleteProductAsync(RequireOrganization().OrganizationId, product.ProductId);
            await ReloadWorkspaceDataAsync();
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(error.Message);
        }
    }

    private async Task ShowStockDialogAsync(ProductInfo product, string transactionType)
    {
        var quantityText = PromptText(
            transactionType == "OUT" ? "Issue stock" : "Adjust stock",
            transactionType == "OUT" ? "Quantity to issue:" : "Adjustment quantity (+/-):");
        if (quantityText is null
            || !int.TryParse(quantityText, NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out var quantity)
            || quantity == 0
            || (transactionType == "OUT" && quantity < 1))
        {
            if (quantityText is not null)
            {
                SetWorkspaceStatus("Enter a non-zero valid stock quantity.");
            }
            return;
        }
        var remarks = PromptText("Stock activity", "Reason / note:");
        if (string.IsNullOrWhiteSpace(remarks) || remarks.Length > 500)
        {
            if (remarks is not null)
            {
                SetWorkspaceStatus("Enter a reason of 1 to 500 characters.");
            }
            return;
        }
        try
        {
            await _apiClient!.AdjustProductStockAsync(
                RequireOrganization().OrganizationId,
                product.ProductId,
                transactionType,
                quantity,
                remarks.Trim());
            await ReloadWorkspaceDataAsync();
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(error.Message);
        }
    }

    private async Task ShowStocktakeDialogAsync(ProductInfo product)
    {
        var countText = PromptText("Stocktake", "Enter the counted quantity:");
        if (countText is null)
        {
            return;
        }
        if (!int.TryParse(countText, NumberStyles.None, CultureInfo.InvariantCulture, out var count)
            || count < 0)
        {
            SetWorkspaceStatus("Enter a whole-number count of zero or more.");
            return;
        }
        var remarks = PromptText("Stocktake", "Reason / note:");
        if (string.IsNullOrWhiteSpace(remarks) || remarks.Length > 500)
        {
            if (remarks is not null)
            {
                SetWorkspaceStatus("Enter a reason of 1 to 500 characters.");
            }
            return;
        }
        try
        {
            await _apiClient!.RecordStocktakeAsync(
                RequireOrganization().OrganizationId,
                product.ProductId,
                count,
                remarks.Trim());
            await ReloadWorkspaceDataAsync();
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(error.Message);
        }
    }

    private async Task ShowCategoriesDialogAsync(IReadOnlyList<CategoryInfo> categories)
    {
        if (_apiClient is null)
        {
            return;
        }
        var dialog = new Window
        {
            Title = "Manage categories",
            Owner = this,
            Width = 560,
            Height = 620,
            MinWidth = 480,
            MinHeight = 480,
            ResizeMode = ResizeMode.CanResize,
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
            Text = "Manage categories",
            FontSize = 21,
            FontWeight = FontWeights.SemiBold
        });
        body.Children.Add(new TextBlock
        {
            Text = "Add categories or remove ones your organization no longer uses.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            FontSize = 11,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 4, 0, 16)
        });
        body.Children.Add(new TextBlock
        {
            Text = "CATEGORY NAME",
            FontSize = 10,
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 0, 0, 5)
        });
        var inputRow = new Grid { Margin = new Thickness(0, 0, 0, 10) };
        inputRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        inputRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        var categoryName = new TextBox
        {
            MinHeight = 36,
            MaxLength = 100,
            VerticalContentAlignment = VerticalAlignment.Center,
            Margin = new Thickness(0, 0, 8, 0)
        };
        inputRow.Children.Add(categoryName);
        var errorText = new TextBlock
        {
            Foreground = System.Windows.Media.Brushes.OrangeRed,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 0, 0, 8)
        };
        var categoryRows = new ObservableCollection<CategoryInfo>(categories);
        var rows = new StackPanel();
        var addButton = new Button
        {
            Content = "Add category",
            Padding = new Thickness(12, 7, 12, 7),
            MinWidth = 100
        };
        if (Application.Current.TryFindResource("PrimaryButton") is Style primaryButtonStyle)
        {
            addButton.Style = primaryButtonStyle;
        }
        addButton.Click += async (_, _) =>
        {
            var name = categoryName.Text.Trim();
            if (string.IsNullOrWhiteSpace(name))
            {
                errorText.Text = "Enter a category name.";
                return;
            }
            addButton.IsEnabled = false;
            try
            {
                var created = await _apiClient.CreateCategoryAsync(
                    RequireOrganization().OrganizationId,
                    name);
                categoryRows.Add(created);
                categoryName.Clear();
                errorText.Text = "";
                await LoadInventoryPageAsync();
                RenderCategories();
            }
            catch (StockWiseApiException error)
            {
                errorText.Text = error.Message;
            }
            finally
            {
                addButton.IsEnabled = true;
            }
        };
        Grid.SetColumn(addButton, 1);
        inputRow.Children.Add(addButton);
        body.Children.Add(inputRow);
        body.Children.Add(errorText);
        body.Children.Add(rows);

        void RenderCategories()
        {
            rows.Children.Clear();
            if (categoryRows.Count == 0)
            {
                rows.Children.Add(new TextBlock
                {
                    Text = "No categories yet.",
                    Foreground = System.Windows.Media.Brushes.LightGray,
                    Margin = new Thickness(0, 8, 0, 8)
                });
            }
            foreach (var category in categoryRows.ToList())
            {
                var row = new Grid { Margin = new Thickness(0, 3, 0, 3) };
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                var card = new Border
                {
                    Background = (System.Windows.Media.Brush)Application.Current.FindResource("SurfaceBrush"),
                    BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
                    BorderThickness = new Thickness(1),
                    Padding = new Thickness(10, 5, 6, 5),
                    Child = row
                };
                row.Children.Add(new TextBlock
                {
                    Text = category.CategoryName,
                    VerticalAlignment = VerticalAlignment.Center
                });
                var removeButton = new Button
                {
                    Content = "Remove",
                    Padding = new Thickness(10, 5, 10, 5),
                    MinWidth = 72,
                    Foreground = System.Windows.Media.Brushes.IndianRed
                };
                removeButton.Click += async (_, _) =>
                {
                    if (MessageBox.Show(
                            dialog,
                            $"Remove “{category.CategoryName}”? Products in this category will become uncategorized.",
                            "Remove category",
                            MessageBoxButton.YesNo,
                            MessageBoxImage.Warning) != MessageBoxResult.Yes)
                    {
                        return;
                    }
                    removeButton.IsEnabled = false;
                    try
                    {
                        await _apiClient.DeleteCategoryAsync(
                            RequireOrganization().OrganizationId,
                            category.CategoryId);
                        categoryRows.Remove(category);
                        errorText.Text = "";
                        await LoadInventoryPageAsync();
                        RenderCategories();
                    }
                    catch (StockWiseApiException error)
                    {
                        errorText.Text = error.Message;
                        removeButton.IsEnabled = true;
                    }
                };
                Grid.SetColumn(removeButton, 1);
                row.Children.Add(removeButton);
                rows.Children.Add(card);
            }
        }

        RenderCategories();
        AddButton(actions, "Close", (_, _) => dialog.Close());
        dialog.ShowDialog();
    }
}
