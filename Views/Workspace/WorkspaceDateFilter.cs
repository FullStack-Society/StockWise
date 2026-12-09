using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Media;

namespace StockWise.Desktop;

internal sealed class WorkspaceDateFilter : Grid
{
    private readonly TextBox _dateText;
    private readonly System.Windows.Controls.Calendar _calendar;
    private readonly Popup _popup;
    private DateTime? _selectedDate;

    public WorkspaceDateFilter()
    {
        Width = 158;
        Height = 34;
        ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var surface = (Brush)Application.Current.FindResource("InputBrush");
        var textBrush = (Brush)Application.Current.FindResource("PrimaryTextBrush");
        var borderBrush = (Brush)Application.Current.FindResource("BorderBrush");
        var field = new Border
        {
            Background = surface,
            BorderBrush = borderBrush,
            BorderThickness = new Thickness(1),
            SnapsToDevicePixels = true
        };
        _dateText = new TextBox
        {
            Text = "Select date",
            Background = Brushes.Transparent,
            Foreground = (Brush)Application.Current.FindResource("MutedBrush"),
            BorderThickness = new Thickness(0),
            Padding = new Thickness(9, 0, 4, 0),
            FontSize = 11,
            VerticalContentAlignment = VerticalAlignment.Center,
            ToolTip = "Type a date or choose one from the calendar"
        };
        _dateText.GotKeyboardFocus += (_, _) =>
        {
            _dateText.Foreground = textBrush;
            if (_selectedDate is null) _dateText.Clear();
        };
        _dateText.LostKeyboardFocus += (_, _) => CommitTypedDate();
        _dateText.PreviewKeyDown += (_, args) =>
        {
            if (args.Key == Key.Enter)
            {
                CommitTypedDate();
                args.Handled = true;
            }
        };
        field.Child = _dateText;
        Children.Add(field);

        var calendarButton = new Button
        {
            Content = "▦",
            Width = 34,
            Height = 32,
            Padding = new Thickness(0),
            Margin = new Thickness(-1, 0, 0, 0),
            Background = surface,
            BorderBrush = borderBrush,
            BorderThickness = new Thickness(1),
            Foreground = textBrush,
            FontSize = 14,
            ToolTip = "Open calendar",
            Cursor = Cursors.Hand
        };
        Grid.SetColumn(calendarButton, 1);
        Children.Add(calendarButton);

        _calendar = new System.Windows.Controls.Calendar
        {
            Width = 250,
            Background = surface,
            Foreground = textBrush,
            BorderBrush = (Brush)Application.Current.FindResource("AccentBrush"),
            BorderThickness = new Thickness(0),
            SelectionMode = CalendarSelectionMode.SingleDate,
            DisplayDate = DateTime.Today
        };
        var calendarStyle = new Style(typeof(System.Windows.Controls.Calendar));
        calendarStyle.Setters.Add(new Setter(Control.BackgroundProperty, surface));
        calendarStyle.Setters.Add(new Setter(Control.ForegroundProperty, textBrush));
        calendarStyle.Setters.Add(new Setter(Control.BorderBrushProperty, borderBrush));
        var dayStyle = new Style(typeof(CalendarDayButton));
        dayStyle.Setters.Add(new Setter(Control.BackgroundProperty, surface));
        dayStyle.Setters.Add(new Setter(Control.ForegroundProperty, textBrush));
        dayStyle.Setters.Add(new Setter(Control.BorderBrushProperty, borderBrush));
        dayStyle.Triggers.Add(new Trigger
        {
            Property = CalendarDayButton.IsMouseOverProperty,
            Value = true,
            Setters =
            {
                new Setter(Control.BackgroundProperty,
                    (Brush)Application.Current.FindResource("AccentHoverBrush")),
                new Setter(Control.BorderBrushProperty,
                    (Brush)Application.Current.FindResource("AccentBrush"))
            }
        });
        dayStyle.Triggers.Add(new Trigger
        {
            Property = CalendarDayButton.IsSelectedProperty,
            Value = true,
            Setters =
            {
                new Setter(Control.BackgroundProperty,
                    (Brush)Application.Current.FindResource("AccentBrush")),
                new Setter(Control.ForegroundProperty, Brushes.White)
            }
        });
        calendarStyle.Resources.Add(typeof(CalendarDayButton), dayStyle);
        var calendarNavigationStyle = new Style(typeof(CalendarButton));
        calendarNavigationStyle.Setters.Add(new Setter(Control.BackgroundProperty, surface));
        calendarNavigationStyle.Setters.Add(new Setter(Control.ForegroundProperty, textBrush));
        calendarStyle.Resources.Add(typeof(CalendarButton), calendarNavigationStyle);
        _calendar.Style = calendarStyle;
        _calendar.SelectedDatesChanged += (_, _) =>
        {
            var value = _calendar.SelectedDate;
            if (value.HasValue)
            {
                SelectedDate = value.Value.Date;
                _popup!.IsOpen = false;
            }
        };
        _popup = new Popup
        {
            PlacementTarget = this,
            Placement = PlacementMode.Bottom,
            StaysOpen = false,
            AllowsTransparency = true,
            Child = new Border
            {
                Background = surface,
                BorderBrush = (Brush)Application.Current.FindResource("BorderBrush"),
                BorderThickness = new Thickness(1),
                Padding = new Thickness(5),
                Child = _calendar
            }
        };
        Children.Add(_popup);
        calendarButton.Click += (_, _) =>
        {
            _calendar.DisplayDate = _selectedDate ?? DateTime.Today;
            _calendar.SelectedDate = _selectedDate;
            _popup.IsOpen = true;
        };
    }

    public event EventHandler? SelectedDateChanged;

    public DateTime? SelectedDate
    {
        get => _selectedDate;
        set
        {
            if (_selectedDate == value) return;
            _selectedDate = value?.Date;
            _calendar.SelectedDate = _selectedDate;
            _dateText.Text = _selectedDate?.ToString("MM/dd/yyyy", CultureInfo.InvariantCulture) ?? "Select date";
            _dateText.Foreground = _selectedDate.HasValue
                ? (Brush)Application.Current.FindResource("PrimaryTextBrush")
                : (Brush)Application.Current.FindResource("MutedBrush");
            SelectedDateChanged?.Invoke(this, EventArgs.Empty);
        }
    }

    public DateTime? DisplayDateStart
    {
        get => _calendar.DisplayDateStart;
        set => _calendar.DisplayDateStart = value;
    }

    public DateTime? DisplayDateEnd
    {
        get => _calendar.DisplayDateEnd;
        set => _calendar.DisplayDateEnd = value;
    }

    private void CommitTypedDate()
    {
        var input = _dateText.Text.Trim();
        if (input.Length == 0 || input.Equals("Select date", StringComparison.OrdinalIgnoreCase))
        {
            SelectedDate = null;
        }
        else if (DateTime.TryParse(input, CultureInfo.CurrentCulture, DateTimeStyles.None, out var parsed)
                 || DateTime.TryParseExact(input, "MM/dd/yyyy", CultureInfo.InvariantCulture, DateTimeStyles.None, out parsed))
        {
            if ((DisplayDateStart is DateTime start && parsed.Date < start.Date)
                || (DisplayDateEnd is DateTime end && parsed.Date > end.Date))
            {
                _dateText.Text = _selectedDate?.ToString("MM/dd/yyyy", CultureInfo.InvariantCulture) ?? "Select date";
                _dateText.Foreground = _selectedDate.HasValue
                    ? (Brush)Application.Current.FindResource("PrimaryTextBrush")
                    : (Brush)Application.Current.FindResource("MutedBrush");
            }
            else
            {
                SelectedDate = parsed.Date;
            }
        }
        else
        {
            _dateText.Text = _selectedDate?.ToString("MM/dd/yyyy", CultureInfo.InvariantCulture) ?? "Select date";
        }
    }
}
