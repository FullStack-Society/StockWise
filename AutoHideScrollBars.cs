using System.Runtime.CompilerServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Threading;

namespace StockWise.Desktop;

internal static class AutoHideScrollBars
{
    private const string PersistentIndicatorTag = "PersistentScrollIndicator";
    private static readonly ConditionalWeakTable<ScrollBar, DispatcherTimer> Timers = new();
    private static bool _registered;

    public static void Register()
    {
        if (_registered)
        {
            return;
        }

        EventManager.RegisterClassHandler(
            typeof(ScrollViewer),
            ScrollViewer.ScrollChangedEvent,
            new ScrollChangedEventHandler(OnScrollChanged),
            handledEventsToo: true);
        _registered = true;
    }

    private static void OnScrollChanged(object sender, ScrollChangedEventArgs args)
    {
        if (sender is not ScrollViewer viewer
            || (args.VerticalChange == 0 && args.HorizontalChange == 0))
        {
            return;
        }

        viewer.ApplyTemplate();
        if (args.VerticalChange != 0)
        {
            Show(GetScrollBar(viewer, Orientation.Vertical));
        }
        if (args.HorizontalChange != 0)
        {
            Show(GetScrollBar(viewer, Orientation.Horizontal));
        }
    }

    private static ScrollBar? GetScrollBar(ScrollViewer viewer, Orientation orientation)
    {
        var partName = orientation == Orientation.Vertical
            ? "PART_VerticalScrollBar"
            : "PART_HorizontalScrollBar";
        if (viewer.Template?.FindName(partName, viewer) is ScrollBar templateBar)
        {
            return templateBar;
        }

        return FindScrollBar(viewer, viewer, orientation);
    }

    public static void KeepVisible(ScrollViewer viewer, Orientation orientation)
    {
        viewer.ApplyTemplate();
        if (GetScrollBar(viewer, orientation) is not { } bar)
        {
            return;
        }

        bar.Tag = PersistentIndicatorTag;
        if (Timers.TryGetValue(bar, out var timer))
        {
            timer.Stop();
        }
        bar.BeginAnimation(UIElement.OpacityProperty, null);
        bar.Opacity = 1;
        bar.IsHitTestVisible = true;
    }

    private static ScrollBar? FindScrollBar(DependencyObject root, DependencyObject current, Orientation orientation)
    {
        var count = VisualTreeHelper.GetChildrenCount(current);
        for (var index = 0; index < count; index++)
        {
            var child = VisualTreeHelper.GetChild(current, index);
            if (child is ScrollBar bar && bar.Orientation == orientation)
            {
                return bar;
            }
            if (child is ScrollViewer && !ReferenceEquals(child, root))
            {
                continue;
            }
            var nested = FindScrollBar(root, child, orientation);
            if (nested is not null)
            {
                return nested;
            }
        }

        return null;
    }

    private static void Show(ScrollBar? bar)
    {
        if (bar is null || bar.Visibility != Visibility.Visible)
        {
            return;
        }

        if (Equals(bar.Tag, PersistentIndicatorTag))
        {
            bar.Opacity = 1;
            bar.IsHitTestVisible = true;
            return;
        }

        bar.IsHitTestVisible = true;
        bar.BeginAnimation(UIElement.OpacityProperty, null);
        bar.Opacity = 0;
        bar.BeginAnimation(UIElement.OpacityProperty, new DoubleAnimation
        {
            From = 0,
            To = 1,
            Duration = TimeSpan.FromMilliseconds(100),
            FillBehavior = FillBehavior.HoldEnd
        });

        var timer = Timers.GetValue(bar, scrollBar =>
        {
            var created = new DispatcherTimer(DispatcherPriority.Input, scrollBar.Dispatcher)
            {
                Interval = TimeSpan.FromMilliseconds(850)
            };
            created.Tick += (_, _) => FadeOut(scrollBar, created);
            return created;
        });
        timer.Stop();
        timer.Start();
    }

    private static void FadeOut(ScrollBar bar, DispatcherTimer timer)
    {
        timer.Stop();
        if (Equals(bar.Tag, PersistentIndicatorTag))
        {
            return;
        }
        if (bar.IsMouseCaptureWithin)
        {
            timer.Start();
            return;
        }

        var animation = new DoubleAnimation
        {
            From = bar.Opacity,
            To = 0,
            Duration = TimeSpan.FromMilliseconds(250),
            FillBehavior = FillBehavior.HoldEnd
        };
        animation.Completed += (_, _) => bar.IsHitTestVisible = false;
        bar.BeginAnimation(UIElement.OpacityProperty, animation);
    }
}
