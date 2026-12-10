using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using StockWise.Desktop.Models;
using StockWise.Desktop.Services;

namespace StockWise.Desktop;

public partial class MainWindow
{
    private async Task ShowNotificationsAsync()
    {
        if (_apiClient is null || _account is null)
        {
            SetWorkspaceStatus("Sign in again to check notifications.");
            return;
        }

        var dialog = new Window
        {
            Title = "Notifications",
            Owner = this,
            Width = 900,
            Height = 520,
            MinWidth = 680,
            MinHeight = 400,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            Background = System.Windows.Media.Brushes.Black
        };
        var layout = new DockPanel { Margin = new Thickness(18) };
        dialog.Content = layout;

        var heading = new StackPanel { Margin = new Thickness(0, 0, 0, 12) };
        heading.Children.Add(new TextBlock
        {
            Text = "Notifications",
            FontSize = 22,
            FontWeight = FontWeights.Bold
        });
        heading.Children.Add(new TextBlock
        {
            Text = "Invitations and organization activity.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 4, 0, 0)
        });
        DockPanel.SetDock(heading, Dock.Top);
        layout.Children.Add(heading);

        var actions = new WrapPanel { Margin = new Thickness(0, 12, 0, 0) };
        DockPanel.SetDock(actions, Dock.Bottom);
        layout.Children.Add(actions);
        var message = new TextBlock
        {
            TextWrapping = TextWrapping.Wrap,
            Foreground = System.Windows.Media.Brushes.LightGray,
            Margin = new Thickness(0, 8, 0, 0)
        };
        DockPanel.SetDock(message, Dock.Bottom);
        layout.Children.Add(message);

        var grid = CreateDataGrid();
        grid.MinHeight = 260;
        AddColumn(grid, "TYPE", nameof(WorkspaceNotificationItem.Type), width: new DataGridLength(0.8, DataGridLengthUnitType.Star));
        AddColumn(grid, "ACTIVITY", nameof(WorkspaceNotificationItem.Activity), width: new DataGridLength(2.2, DataGridLengthUnitType.Star));
        AddColumn(grid, "ORGANIZATION", nameof(WorkspaceNotificationItem.Organization), width: new DataGridLength(1.4, DataGridLengthUnitType.Star));
        AddColumn(grid, "DETAILS", nameof(WorkspaceNotificationItem.Details), width: new DataGridLength(1.5, DataGridLengthUnitType.Star));
        AddColumn(grid, "DATE", nameof(WorkspaceNotificationItem.Date), width: new DataGridLength(1.2, DataGridLengthUnitType.Star));
        AddColumn(grid, "STATUS", nameof(WorkspaceNotificationItem.Status), width: new DataGridLength(0.7, DataGridLengthUnitType.Star));
        layout.Children.Add(grid);

        async Task ReloadAsync()
        {
            var email = _account.Email;
            var invitationsTask = _apiClient.GetPendingInvitationsAsync(email);
            var leaveNotificationsTask = _apiClient.GetOrganizationLeaveNotificationsAsync(email);
            var canViewLoginActivity = _activeOrganization?.Role.Equals(
                "owner", StringComparison.OrdinalIgnoreCase) == true
                || _activeOrganization?.Role.Equals(
                    "manager", StringComparison.OrdinalIgnoreCase) == true;
            var loginNotificationsTask = canViewLoginActivity && _activeOrganization is not null
                ? _apiClient.GetOrganizationLoginNotificationsAsync(_activeOrganization.OrganizationId)
                : Task.FromResult<IReadOnlyList<OrganizationLoginNotificationInfo>>([]);

            await Task.WhenAll(invitationsTask, leaveNotificationsTask, loginNotificationsTask);

            var items = invitationsTask.Result
                .Select(invitation => new WorkspaceNotificationItem(
                    WorkspaceNotificationKind.Invitation,
                    invitation.InvitationId,
                    invitation.OrganizationId,
                    "Invitation",
                    $"Join as {invitation.Role}",
                    invitation.OrganizationName,
                    $"Invited by {invitation.InvitedByEmail}",
                    invitation.CreatedAt,
                    "Pending"))
                .Concat(leaveNotificationsTask.Result.Select(notification =>
                    new WorkspaceNotificationItem(
                        WorkspaceNotificationKind.OrganizationLeave,
                        notification.NotificationId,
                        notification.OrganizationId,
                        "Organization",
                        $"{notification.ActorName} left",
                        notification.OrganizationName,
                        notification.ActorEmail,
                        notification.CreatedAt,
                        notification.ReadAt is null ? "Unread" : "Read")))
                .Concat(loginNotificationsTask.Result.Select(notification =>
                    new WorkspaceNotificationItem(
                        WorkspaceNotificationKind.MemberLogin,
                        notification.NotificationId,
                        notification.OrganizationId,
                        "Member activity",
                        $"{notification.ActorName} signed in",
                        _activeOrganization?.OrganizationName ?? "Organization",
                        notification.ActorRole,
                        notification.CreatedAt,
                        notification.ReadAt is null ? "Unread" : "Read")))
                .OrderByDescending(item => item.SortDate)
                .ToList();

            grid.ItemsSource = items;
            var unreadCount = items.Count(item =>
                item.Kind == WorkspaceNotificationKind.Invitation || item.Status == "Unread");
            SetNotificationBadge(unreadCount);
            message.Text = items.Count == 0 ? "You’re all caught up." : "";
        }

        AddButton(actions, "Accept invitation", async (_, _) =>
        {
            if (grid.SelectedItem is not WorkspaceNotificationItem
                {
                    Kind: WorkspaceNotificationKind.Invitation
                } invitation)
            {
                message.Text = "Select an invitation first.";
                return;
            }

            try
            {
                var response = await _apiClient.RespondToOrganizationInvitationAsync(
                    invitation.Id, _account.Email, true);
                dialog.Close();
                await LoadOrganizationsAsync(_account.Email, response.OrganizationId);
                SetWorkspaceStatus($"Joined {invitation.Organization}.");
            }
            catch (StockWiseApiException error)
            {
                message.Text = error.Message;
            }
        }, true);

        AddButton(actions, "Decline invitation", async (_, _) =>
        {
            if (grid.SelectedItem is not WorkspaceNotificationItem
                {
                    Kind: WorkspaceNotificationKind.Invitation
                } invitation)
            {
                message.Text = "Select an invitation first.";
                return;
            }

            try
            {
                await _apiClient.RespondToOrganizationInvitationAsync(
                    invitation.Id, _account.Email, false);
                await ReloadAsync();
            }
            catch (StockWiseApiException error)
            {
                message.Text = error.Message;
            }
        });

        AddButton(actions, "Mark as read", async (_, _) =>
        {
            if (grid.SelectedItem is not WorkspaceNotificationItem notification
                || notification.Kind == WorkspaceNotificationKind.Invitation)
            {
                message.Text = "Select an unread organization notification.";
                return;
            }

            try
            {
                if (notification.Kind == WorkspaceNotificationKind.MemberLogin)
                {
                    await _apiClient.MarkOrganizationLoginNotificationReadAsync(
                        notification.OrganizationId, notification.Id);
                }
                else
                {
                    await _apiClient.MarkOrganizationLeaveNotificationReadAsync(
                        notification.Id, _account.Email);
                }
                await ReloadAsync();
            }
            catch (StockWiseApiException error)
            {
                message.Text = error.Message;
            }
        });

        AddButton(actions, "Delete activity", async (_, _) =>
        {
            if (grid.SelectedItem is not WorkspaceNotificationItem
                {
                    Kind: WorkspaceNotificationKind.OrganizationLeave
                } notification)
            {
                message.Text = "Select an organization activity notification to delete.";
                return;
            }

            try
            {
                await _apiClient.DeleteOrganizationLeaveNotificationAsync(
                    notification.Id, _account.Email);
                await ReloadAsync();
            }
            catch (StockWiseApiException error)
            {
                message.Text = error.Message;
            }
        });

        AddButton(actions, "Refresh", async (_, _) =>
        {
            try
            {
                await ReloadAsync();
            }
            catch (StockWiseApiException error)
            {
                message.Text = error.Message;
            }
        });
        AddButton(actions, "Close", (_, _) => dialog.Close());

        try
        {
            await ReloadAsync();
        }
        catch (StockWiseApiException error)
        {
            message.Text = error.Message;
        }

        dialog.ShowDialog();
    }

    private async Task RefreshNotificationBadgeAsync()
    {
        if (_apiClient is null || _account is null || _activeOrganization is null)
        {
            SetNotificationBadge(0);
            return;
        }

        var invitationsTask = _apiClient.GetPendingInvitationsAsync(_account.Email);
        var leaveNotificationsTask =
            _apiClient.GetOrganizationLeaveNotificationsAsync(_account.Email);
        var canViewLoginActivity = _activeOrganization.Role.Equals(
            "owner", StringComparison.OrdinalIgnoreCase)
            || _activeOrganization.Role.Equals("manager", StringComparison.OrdinalIgnoreCase);
        var loginNotificationsTask = canViewLoginActivity
            ? _apiClient.GetOrganizationLoginNotificationsAsync(_activeOrganization.OrganizationId)
            : Task.FromResult<IReadOnlyList<OrganizationLoginNotificationInfo>>([]);

        await Task.WhenAll(invitationsTask, leaveNotificationsTask, loginNotificationsTask);
        var count = invitationsTask.Result.Count
            + leaveNotificationsTask.Result.Count(notification => notification.ReadAt is null)
            + loginNotificationsTask.Result.Count(notification => notification.ReadAt is null);
        SetNotificationBadge(count);
    }

    private void SetNotificationBadge(int count)
    {
        WorkspaceNotificationCountText.Text = count > 9
            ? "9+"
            : count.ToString(CultureInfo.InvariantCulture);
        WorkspaceNotificationBadge.Visibility = count > 0
            ? Visibility.Visible
            : Visibility.Collapsed;
    }

    private enum WorkspaceNotificationKind
    {
        Invitation,
        OrganizationLeave,
        MemberLogin
    }

    private sealed class WorkspaceNotificationItem(
        WorkspaceNotificationKind kind,
        int id,
        int organizationId,
        string type,
        string activity,
        string organization,
        string details,
        string createdAt,
        string status)
    {
        public WorkspaceNotificationKind Kind { get; } = kind;
        public int Id { get; } = id;
        public int OrganizationId { get; } = organizationId;
        public string Type { get; } = type;
        public string Activity { get; } = activity;
        public string Organization { get; } = organization;
        public string Details { get; } = details;
        public string Date { get; } = FormatNotificationDate(createdAt);
        public string Status { get; } = status;
        public DateTimeOffset SortDate { get; } = DateTimeOffset.TryParse(
            createdAt,
            CultureInfo.InvariantCulture,
            DateTimeStyles.AssumeUniversal,
            out var parsed)
                ? parsed
                : DateTimeOffset.MinValue;
    }

    private static string FormatNotificationDate(string value) =>
        DateTimeOffset.TryParse(
            value,
            CultureInfo.InvariantCulture,
            DateTimeStyles.AssumeUniversal,
            out var parsed)
            ? parsed.ToLocalTime().ToString("g", CultureInfo.CurrentCulture)
            : value;
}
