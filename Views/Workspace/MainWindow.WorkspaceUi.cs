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

    private StackPanel BeginPage(Grid page, string title, string description)
    {
        page.Children.Clear();
        page.RowDefinitions.Clear();
        page.ColumnDefinitions.Clear();
        _workspaceSearchBox = null;
        var root = new StackPanel();
        page.Children.Add(new ScrollViewer
        {
            Content = root,
            VerticalScrollBarVisibility = ScrollBarVisibility.Hidden,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled
        });
        root.Children.Add(new TextBlock
        {
            Text = title,
            FontSize = 30,
            FontWeight = FontWeights.Bold,
            Margin = new Thickness(0, 0, 0, 1)
        });
        root.Children.Add(new TextBlock
        {
            Text = description,
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 5, 0, 10),
            FontSize = 12,
            TextWrapping = TextWrapping.Wrap
        });
        root.Children.Add(new Border
        {
            Width = 36,
            Height = 2,
            HorizontalAlignment = HorizontalAlignment.Left,
            Background = (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush"),
            Margin = new Thickness(0, 0, 0, 14)
        });
        return root;
    }

    private static Button AddButton(
        Panel panel,
        string text,
        RoutedEventHandler onClick,
        bool primary = false)
    {
        var margin = panel switch
        {
            WrapPanel => new Thickness(0, 0, 10, 10),
            Grid => new Thickness(4, 2, 4, 2),
            StackPanel { Orientation: Orientation.Horizontal } => new Thickness(0, 0, 8, 0),
            _ => new Thickness(0, 0, 0, 8)
        };
        var button = new Button
        {
            Content = text,
            Margin = margin,
            Padding = new Thickness(14, 8, 14, 8),
            MinWidth = 88,
            MinHeight = 36
        };
        if (primary && Application.Current.TryFindResource("PrimaryButton") is Style style)
        {
            button.Style = style;
        }
        button.Click += onClick;
        panel.Children.Add(button);
        return button;
    }

    private static TextBox AddTextField(Panel panel, string label, string value = "")
    {
        panel.Children.Add(new TextBlock
        {
            Text = label,
            FontSize = 10,
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 7, 0, 4)
        });
        var textBox = new TextBox
        {
            Text = value,
            MinHeight = 32,
            Padding = new Thickness(8, 5, 8, 5)
        };
        panel.Children.Add(textBox);
        return textBox;
    }

    private static DataGrid CreateDataGrid()
    {
        return new DataGrid
        {
            AutoGenerateColumns = false,
            IsReadOnly = true,
            CanUserAddRows = false,
            SelectionMode = DataGridSelectionMode.Single,
            SelectionUnit = DataGridSelectionUnit.FullRow,
            MinHeight = 260,
            Margin = new Thickness(0, 4, 0, 10)
        };
    }

    private static void AddColumn(
        DataGrid grid,
        string header,
        string property,
        string? format = null,
        DataGridLength? width = null)
    {
        var column = new DataGridTextColumn
        {
            Header = header,
            Binding = new System.Windows.Data.Binding(property),
            Width = width ?? new DataGridLength(1, DataGridLengthUnitType.Star)
        };
        if (format is not null)
        {
            column.Binding = new System.Windows.Data.Binding(property)
            {
                StringFormat = format
            };
        }
        grid.Columns.Add(column);
    }

    private OrganizationInfo RequireOrganization()
    {
        return _activeOrganization
            ?? throw new StockWiseApiException("Choose an organization before using this section.");
    }

    private void ShowDataDialog(string title, UIElement content)
    {
        var dialog = new Window
        {
            Title = title,
            Owner = this,
            Width = 760,
            Height = 500,
            WindowStartupLocation = WindowStartupLocation.CenterOwner
        };
        dialog.Content = new Border { Padding = new Thickness(16), Child = content };
        dialog.ShowDialog();
    }

    private string? PromptText(string title, string prompt, string initialValue = "")
    {
        var dialog = new Window
        {
            Title = title,
            Owner = this,
            Width = 400,
            Height = 190,
            ResizeMode = ResizeMode.NoResize,
            WindowStartupLocation = WindowStartupLocation.CenterOwner
        };
        var panel = new StackPanel { Margin = new Thickness(16) };
        dialog.Content = panel;
        panel.Children.Add(new TextBlock { Text = prompt, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 10) });
        var input = new TextBox { Text = initialValue, MinHeight = 32, Padding = new Thickness(7, 4, 7, 4) };
        panel.Children.Add(input);
        var actions = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 14, 0, 0) };
        panel.Children.Add(actions);
        string? result = null;
        var cancel = new Button { Content = "Cancel", Margin = new Thickness(0, 0, 8, 0), Padding = new Thickness(10, 5, 10, 5) };
        cancel.Click += (_, _) => dialog.Close();
        actions.Children.Add(cancel);
        var ok = new Button { Content = "OK", Padding = new Thickness(10, 5, 10, 5) };
        ok.Click += (_, _) => { result = input.Text; dialog.Close(); };
        actions.Children.Add(ok);
        dialog.Loaded += (_, _) => input.Focus();
        dialog.ShowDialog();
        return result;
    }
}
