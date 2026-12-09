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

    private StackPanel BeginPage(
        Grid page,
        string title,
        string description)
    {
        page.Children.Clear();
        page.RowDefinitions.Clear();
        page.ColumnDefinitions.Clear();
        _workspaceSearchBox = null;
        var root = new StackPanel { Margin = new Thickness(0, 0, 32, 0) };
        var pageScroll = new ScrollViewer
        {
            Content = root,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
            Margin = new Thickness(0, 0, -32, 0)
        };
        pageScroll.Loaded += (_, _) =>
        {
            pageScroll.ScrollToTop();
            NormalizeWorkspaceTheme(pageScroll);
        };
        page.Children.Add(pageScroll);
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
        return root;
    }

    private void ShowPageSkeleton(Grid page)
    {
        var pageDetails = page == DashboardPage
            ? (Title: "Dashboard", Description: "Inventory and purchase activity at a glance.")
            : page == InventoryPage
                ? (Title: "Inventory", Description: "Search, manage, and review your stock.")
                : page == OrdersPage
                    ? (Title: "Orders", Description: "Track purchase orders and deliveries.")
                    : page == SalesPage
                        ? (Title: "Sales", Description: "Scan or search inventory and complete a sale.")
                        : page == ReportsPage
                            ? (Title: "Reports & Analytics", Description: "Inventory value, sales, and stock movement.")
                            : page == UsersPage
                                ? (Title: "Users", Description: "Manage organization members and roles.")
                                : (Title: "Account Settings", Description: "Manage your profile and preferences.");
        var root = BeginPage(page, pageDetails.Title, pageDetails.Description);
        root.Children.Clear();

        var heading = new StackPanel { Margin = new Thickness(0, 0, 0, 8) };
        heading.Children.Add(CreateSkeletonBlock(260, 28));
        heading.Children.Add(CreateSkeletonBlock(380, 12, new Thickness(0, 10, 0, 0)));
        root.Children.Add(heading);

        var stats = new UniformGrid { Columns = 4, Margin = new Thickness(0, 8, 0, 14) };
        for (var index = 0; index < 4; index++)
        {
            var stat = CreateSkeletonPanel(new Thickness(0, 0, 8, 0), 92);
            stat.Child = new StackPanel
            {
                Children =
                {
                    CreateSkeletonBlock(92, 10),
                    CreateSkeletonBlock(74, 24, new Thickness(0, 14, 0, 0))
                }
            };
            stats.Children.Add(stat);
        }
        root.Children.Add(stats);

        var panels = new Grid();
        panels.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1.4, GridUnitType.Star) });
        panels.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(0.8, GridUnitType.Star) });
        var rowsPanel = CreateSkeletonPanel(new Thickness(0, 0, 8, 0), 280);
        var rows = new StackPanel();
        rows.Children.Add(CreateSkeletonBlock(160, 18));
        for (var index = 0; index < 5; index++)
        {
            var row = new StackPanel { Margin = new Thickness(0, 22, 0, 0) };
            row.Children.Add(CreateSkeletonBlock(index % 2 == 0 ? 260 : 210, 12));
            row.Children.Add(CreateSkeletonBlock(150, 10, new Thickness(0, 8, 0, 0)));
            rows.Children.Add(row);
        }
        rowsPanel.Child = rows;
        panels.Children.Add(rowsPanel);

        var chartPanel = CreateSkeletonPanel(new Thickness(8, 0, 0, 0), 280);
        var chartContent = new StackPanel();
        chartContent.Children.Add(CreateSkeletonBlock(170, 18));
        chartContent.Children.Add(CreateSkeletonBlock(double.NaN, 190, new Thickness(0, 24, 0, 0), stretch: true));
        chartPanel.Child = chartContent;
        Grid.SetColumn(chartPanel, 1);
        panels.Children.Add(chartPanel);
        root.Children.Add(panels);
        System.Windows.Automation.AutomationProperties.SetName(page, $"Loading {pageDetails.Title}");
    }

    private void ShowWorkspacePageError(Grid page, string message)
    {
        var title = page == InventoryPage ? "Inventory"
            : page == OrdersPage ? "Orders"
            : page == SalesPage ? "Sales"
            : page == ReportsPage ? "Reports & Analytics"
            : page == UsersPage ? "Users"
            : page == SettingsPage ? "Account Settings"
            : "Dashboard";
        var root = BeginPage(page, title, "We could not load this page.");
        root.Children.Add(new TextBlock
        {
            Text = message,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 8, 0, 0)
        });
    }

    private Border CreateSkeletonPanel(Thickness margin, double minimumHeight) => new()
    {
        Background = (System.Windows.Media.Brush)Application.Current.FindResource("SkeletonPanelBrush"),
        BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
        BorderThickness = new Thickness(1),
        CornerRadius = new CornerRadius(8),
        Padding = new Thickness(18),
        Margin = margin,
        MinHeight = minimumHeight
    };

    private Border CreateSkeletonBlock(
        double width,
        double height,
        Thickness? margin = null,
        bool stretch = false)
    {
        var block = new Border
        {
            Width = stretch ? double.NaN : width,
            Height = height,
            HorizontalAlignment = stretch ? HorizontalAlignment.Stretch : HorizontalAlignment.Left,
            Background = (System.Windows.Media.Brush)Application.Current.FindResource("SkeletonBrush"),
            CornerRadius = new CornerRadius(6),
            Margin = margin ?? new Thickness(0)
        };
        block.BeginAnimation(UIElement.OpacityProperty, new System.Windows.Media.Animation.DoubleAnimation(
            0.45,
            0.9,
            TimeSpan.FromSeconds(1.2))
        {
            AutoReverse = true,
            RepeatBehavior = System.Windows.Media.Animation.RepeatBehavior.Forever
        });
        return block;
    }

    private void ApplyWorkspaceTheme(string? requestedTheme)
    {
        var useLightTheme = requestedTheme?.Equals("light", StringComparison.OrdinalIgnoreCase) == true;
        if (requestedTheme?.Equals("system", StringComparison.OrdinalIgnoreCase) == true)
        {
            try
            {
                var systemLightTheme = Microsoft.Win32.Registry.GetValue(
                    @"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize",
                    "AppsUseLightTheme",
                    0);
                useLightTheme = Convert.ToInt32(systemLightTheme, CultureInfo.InvariantCulture) == 1;
            }
            catch (Exception error) when (error is ArgumentException or System.Security.SecurityException)
            {
                useLightTheme = false;
            }
        }

        var palette = FindPaletteDictionary(Application.Current.Resources);
        var colors = useLightTheme
            ? new Dictionary<string, System.Windows.Media.Color>
            {
                ["AppInkBrush"] = System.Windows.Media.Color.FromRgb(0xE9, 0xF0, 0xF1),
                ["SidebarBackgroundBrush"] = System.Windows.Media.Color.FromRgb(0xED, 0xF4, 0xF4),
                ["HeaderBackgroundBrush"] = System.Windows.Media.Color.FromRgb(0xF5, 0xF8, 0xF7),
                ["PrimaryTextBrush"] = System.Windows.Media.Color.FromRgb(0x1B, 0x29, 0x34),
                ["InputBrush"] = System.Windows.Media.Color.FromArgb(0xC7, 0xDE, 0xEB, 0xEC),
                ["InputTextBrush"] = System.Windows.Media.Color.FromRgb(0x1B, 0x29, 0x34),
                ["OptionBrush"] = System.Windows.Media.Color.FromRgb(0xFF, 0xFE, 0xFA),
                ["HoverBrush"] = System.Windows.Media.Color.FromArgb(0x14, 0x27, 0x4B, 0x60),
                ["AccentHoverBrush"] = System.Windows.Media.Color.FromArgb(0x20, 0xB8, 0x5B, 0x1B),
                ["DangerBrush"] = System.Windows.Media.Color.FromRgb(0xB4, 0x23, 0x2B),
                ["SuccessBrush"] = System.Windows.Media.Color.FromRgb(0x26, 0x73, 0x4C),
                ["ActiveNavigationBrush"] = System.Windows.Media.Color.FromArgb(0x17, 0x27, 0x4B, 0x60),
                ["ActiveNavigationBorderBrush"] = System.Windows.Media.Color.FromArgb(0x33, 0x49, 0x4A, 0x5B),
                ["SkeletonBrush"] = System.Windows.Media.Color.FromArgb(0x14, 0x1B, 0x29, 0x34),
                ["SkeletonPanelBrush"] = System.Windows.Media.Color.FromArgb(0xC2, 0xFF, 0xFF, 0xFF),
                ["DataGridBackgroundBrush"] = System.Windows.Media.Color.FromArgb(0xDB, 0xFF, 0xFF, 0xFF),
                ["DataGridRowBrush"] = System.Windows.Media.Color.FromArgb(0xC2, 0xFF, 0xFF, 0xFF),
                ["ScrollBarThumbBrush"] = System.Windows.Media.Color.FromArgb(0xAD, 0x1B, 0x29, 0x34),
                ["ScrollBarThumbHoverBrush"] = System.Windows.Media.Color.FromRgb(0x1B, 0x29, 0x34),
                ["TealGlowBrush"] = System.Windows.Media.Color.FromArgb(0x16, 0x3B, 0x78, 0x80),
                ["AccentGlowBrush"] = System.Windows.Media.Color.FromArgb(0x18, 0xD6, 0x7A, 0x34),
                ["PanelBrush"] = System.Windows.Media.Color.FromArgb(0xDB, 0xFF, 0xFE, 0xFA),
                ["BorderBrush"] = System.Windows.Media.Color.FromArgb(0x33, 0x31, 0x4A, 0x5B),
                ["MutedBrush"] = System.Windows.Media.Color.FromArgb(0xAD, 0x1B, 0x29, 0x34),
                ["AccentBrush"] = System.Windows.Media.Color.FromRgb(0xB8, 0x5B, 0x1B),
                ["AccentSoftBrush"] = System.Windows.Media.Color.FromArgb(0x1F, 0xB8, 0x5B, 0x1B),
                ["SurfaceBrush"] = System.Windows.Media.Color.FromArgb(0xC2, 0xFF, 0xFF, 0xFF)
            }
            : new Dictionary<string, System.Windows.Media.Color>
            {
                ["AppInkBrush"] = System.Windows.Media.Color.FromRgb(0x05, 0x0A, 0x12),
                ["SidebarBackgroundBrush"] = System.Windows.Media.Color.FromRgb(0x07, 0x09, 0x0D),
                ["HeaderBackgroundBrush"] = System.Windows.Media.Color.FromRgb(0x08, 0x0B, 0x10),
                ["PrimaryTextBrush"] = System.Windows.Media.Color.FromRgb(0xFF, 0xFF, 0xFF),
                ["InputBrush"] = System.Windows.Media.Color.FromArgb(0x0B, 0xFF, 0xFF, 0xFF),
                ["InputTextBrush"] = System.Windows.Media.Color.FromRgb(0xFF, 0xFF, 0xFF),
                ["OptionBrush"] = System.Windows.Media.Color.FromRgb(0x15, 0x1C, 0x26),
                ["HoverBrush"] = System.Windows.Media.Color.FromArgb(0x14, 0xFF, 0xFF, 0xFF),
                ["AccentHoverBrush"] = System.Windows.Media.Color.FromArgb(0x2A, 0xE0, 0x7A, 0x2E),
                ["DangerBrush"] = System.Windows.Media.Color.FromRgb(0xFF, 0x77, 0x7E),
                ["SuccessBrush"] = System.Windows.Media.Color.FromRgb(0x27, 0x84, 0x51),
                ["ActiveNavigationBrush"] = System.Windows.Media.Color.FromArgb(0x17, 0xFF, 0xFF, 0xFF),
                ["ActiveNavigationBorderBrush"] = System.Windows.Media.Color.FromArgb(0x2E, 0xFF, 0xFF, 0xFF),
                ["SkeletonBrush"] = System.Windows.Media.Color.FromArgb(0x14, 0xFF, 0xFF, 0xFF),
                ["SkeletonPanelBrush"] = System.Windows.Media.Color.FromArgb(0x14, 0xFF, 0xFF, 0xFF),
                ["DataGridBackgroundBrush"] = System.Windows.Media.Color.FromArgb(0x08, 0x00, 0x00, 0x00),
                ["DataGridRowBrush"] = System.Windows.Media.Color.FromArgb(0x08, 0x00, 0x00, 0x00),
                ["ScrollBarThumbBrush"] = System.Windows.Media.Color.FromArgb(0x99, 0xFF, 0xFF, 0xFF),
                ["ScrollBarThumbHoverBrush"] = System.Windows.Media.Color.FromArgb(0xCC, 0xFF, 0xFF, 0xFF),
                ["TealGlowBrush"] = System.Windows.Media.Color.FromArgb(0x16, 0x3B, 0x78, 0x80),
                ["AccentGlowBrush"] = System.Windows.Media.Color.FromArgb(0x18, 0xD6, 0x7A, 0x34),
                ["PanelBrush"] = System.Windows.Media.Color.FromRgb(0x0B, 0x11, 0x1A),
                ["BorderBrush"] = System.Windows.Media.Color.FromArgb(0x24, 0xFF, 0xFF, 0xFF),
                ["MutedBrush"] = System.Windows.Media.Color.FromArgb(0x99, 0xFF, 0xFF, 0xFF),
                ["AccentBrush"] = System.Windows.Media.Color.FromRgb(0xE0, 0x7A, 0x2E),
                ["AccentSoftBrush"] = System.Windows.Media.Color.FromArgb(0x2E, 0xE0, 0x7A, 0x2E),
                ["SurfaceBrush"] = System.Windows.Media.Color.FromArgb(0x33, 0x00, 0x00, 0x00)
            };

        foreach (var (key, color) in colors)
        {
            palette[key] = new System.Windows.Media.SolidColorBrush(color);
        }

        palette["WorkspaceBackgroundBrush"] = useLightTheme
            ? new System.Windows.Media.LinearGradientBrush(
            [
                new System.Windows.Media.GradientStop(System.Windows.Media.Color.FromRgb(0xED, 0xF3, 0xF5), 0),
                new System.Windows.Media.GradientStop(System.Windows.Media.Color.FromRgb(0xE8, 0xEE, 0xF1), 0.52),
                new System.Windows.Media.GradientStop(System.Windows.Media.Color.FromRgb(0xF4, 0xF1, 0xEC), 1)
            ], new System.Windows.Point(0, 0), new System.Windows.Point(0, 1))
            : new System.Windows.Media.LinearGradientBrush(
            [
                new System.Windows.Media.GradientStop(System.Windows.Media.Color.FromRgb(0x12, 0x30, 0x3C), 0),
                new System.Windows.Media.GradientStop(System.Windows.Media.Color.FromRgb(0x2B, 0x58, 0x67), 0.25),
                new System.Windows.Media.GradientStop(System.Windows.Media.Color.FromRgb(0x81, 0x3C, 0x1D), 0.55),
                new System.Windows.Media.GradientStop(System.Windows.Media.Color.FromRgb(0x30, 0x1E, 0x1F), 0.85),
                new System.Windows.Media.GradientStop(System.Windows.Media.Color.FromRgb(0x06, 0x09, 0x0E), 1)
            ], new System.Windows.Point(0, 0), new System.Windows.Point(0, 1));

        SelectNavigation(
            _activePage switch
            {
                "Inventory" => InventoryNavButton,
                "Orders" => OrdersNavButton,
                "Sales" => SalesNavButton,
                "Reports" => ReportsNavButton,
                "Users" => UsersNavButton,
                "Settings" => SettingsNavButton,
                _ => DashboardNavButton
            },
            DashboardNavButton, InventoryNavButton, OrdersNavButton,
            SalesNavButton, ReportsNavButton, UsersNavButton, SettingsNavButton);
    }

    private void NormalizeWorkspaceTheme(DependencyObject root)
    {
        var muted = (System.Windows.Media.Brush)Application.Current.FindResource("MutedBrush");
        var primary = (System.Windows.Media.Brush)Application.Current.FindResource("PrimaryTextBrush");
        var borderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush");
        var surface = (System.Windows.Media.Brush)Application.Current.FindResource("SurfaceBrush");
        var input = (System.Windows.Media.Brush)Application.Current.FindResource("InputBrush");

        void NormalizeBrush(ref System.Windows.Media.Brush? brush)
        {
            if (brush is not System.Windows.Media.SolidColorBrush solid)
            {
                return;
            }

            var color = solid.Color;
            if (color == System.Windows.Media.Color.FromRgb(0xD3, 0xD3, 0xD3)
                || color == System.Windows.Media.Color.FromArgb(0x99, 0xFF, 0xFF, 0xFF))
            {
                brush = muted;
            }
            else if (color == System.Windows.Media.Colors.White
                || color == System.Windows.Media.Color.FromRgb(0xF6, 0xF7, 0xF9))
            {
                brush = primary;
            }
            else if (color == System.Windows.Media.Color.FromArgb(0x24, 0xFF, 0xFF, 0xFF))
            {
                brush = borderBrush;
            }
            else if (color == System.Windows.Media.Color.FromArgb(0x0B, 0xFF, 0xFF, 0xFF))
            {
                brush = input;
            }
            else if (color == System.Windows.Media.Color.FromArgb(0x12, 0, 0, 0))
            {
                brush = surface;
            }
        }

        if (root is TextBlock textBlock)
        {
            var foreground = textBlock.Foreground;
            NormalizeBrush(ref foreground);
            textBlock.Foreground = foreground ?? primary;
        }
        else if (root is Control control)
        {
            var foreground = control.Foreground;
            NormalizeBrush(ref foreground);
            control.Foreground = foreground ?? primary;
            var background = control.Background;
            NormalizeBrush(ref background);
            if (background is not null)
            {
                control.Background = background;
            }
        }
        else if (root is Border border)
        {
            var borderBrushValue = border.BorderBrush;
            NormalizeBrush(ref borderBrushValue);
            if (borderBrushValue is not null)
            {
                border.BorderBrush = borderBrushValue;
            }
            var background = border.Background;
            NormalizeBrush(ref background);
            if (background is not null)
            {
                border.Background = background;
            }
        }

        for (var index = 0; index < System.Windows.Media.VisualTreeHelper.GetChildrenCount(root); index++)
        {
            NormalizeWorkspaceTheme(System.Windows.Media.VisualTreeHelper.GetChild(root, index));
        }
    }

    private static ResourceDictionary FindPaletteDictionary(ResourceDictionary dictionary)
    {
        if (dictionary.Contains("AccentBrush"))
        {
            return dictionary;
        }

        foreach (var mergedDictionary in dictionary.MergedDictionaries)
        {
            try
            {
                return FindPaletteDictionary(mergedDictionary);
            }
            catch (KeyNotFoundException)
            {
            }
        }

        throw new KeyNotFoundException("The StockWise theme palette could not be found.");
    }

    private static void StyleWorkspaceDatePicker(DatePicker datePicker)
    {
        var surface = (System.Windows.Media.Brush)Application.Current.FindResource("InputBrush");
        var text = (System.Windows.Media.Brush)Application.Current.FindResource("PrimaryTextBrush");
        var border = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush");
        var calendarStyle = new Style(typeof(System.Windows.Controls.Calendar));
        calendarStyle.Setters.Add(new Setter(Control.BackgroundProperty, surface));
        calendarStyle.Setters.Add(new Setter(Control.ForegroundProperty, text));
        calendarStyle.Setters.Add(new Setter(Control.BorderBrushProperty, border));
        calendarStyle.Setters.Add(new Setter(Control.BorderThicknessProperty, new Thickness(1)));
        var dayStyle = new Style(typeof(System.Windows.Controls.Primitives.CalendarDayButton));
        dayStyle.Setters.Add(new Setter(Control.BackgroundProperty, surface));
        dayStyle.Setters.Add(new Setter(Control.ForegroundProperty, text));
        dayStyle.Setters.Add(new Setter(Control.BorderBrushProperty, border));
        var navigationStyle = new Style(typeof(System.Windows.Controls.Primitives.CalendarButton));
        navigationStyle.Setters.Add(new Setter(Control.BackgroundProperty, surface));
        navigationStyle.Setters.Add(new Setter(Control.ForegroundProperty, text));
        var calendarItemStyle = new Style(typeof(System.Windows.Controls.Primitives.CalendarItem));
        calendarItemStyle.Setters.Add(new Setter(Control.BackgroundProperty, surface));
        calendarItemStyle.Setters.Add(new Setter(Control.ForegroundProperty, text));
        calendarItemStyle.Setters.Add(new Setter(Control.BorderBrushProperty, border));
        calendarStyle.Resources.Add(typeof(System.Windows.Controls.Primitives.CalendarDayButton), dayStyle);
        calendarStyle.Resources.Add(typeof(System.Windows.Controls.Primitives.CalendarButton), navigationStyle);
        calendarStyle.Resources.Add(typeof(System.Windows.Controls.Primitives.CalendarItem), calendarItemStyle);
        datePicker.Background = surface;
        datePicker.Foreground = text;
        datePicker.BorderBrush = border;
        datePicker.Padding = new Thickness(8, 0, 8, 0);
        datePicker.CalendarStyle = calendarStyle;
        datePicker.SelectedDateFormat = DatePickerFormat.Short;
        datePicker.Resources.Add(typeof(System.Windows.Controls.Primitives.DatePickerTextBox),
            (Style)Application.Current.FindResource("OrdersDatePickerTextBoxStyle"));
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

    private static bool IsInsideElement(DependencyObject? source, DependencyObject container)
    {
        for (var current = source; current is not null;)
        {
            if (ReferenceEquals(current, container)) return true;
            DependencyObject? parent = null;
            try
            {
                parent = System.Windows.Media.VisualTreeHelper.GetParent(current);
            }
            catch (InvalidOperationException)
            {
                // Content elements use the logical tree instead of the visual tree.
            }
            current = parent ?? System.Windows.LogicalTreeHelper.GetParent(current);
        }
        return false;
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
