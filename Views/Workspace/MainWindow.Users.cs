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

    private async Task LoadUsersPageAsync()
    {
        if (_apiClient is null)
        {
            return;
        }
        try
        {
            var organization = RequireOrganization();
            _organizationMembers = organization.Role.Equals("owner", StringComparison.OrdinalIgnoreCase)
                || organization.Role.Equals("manager", StringComparison.OrdinalIgnoreCase)
                ? await _apiClient.GetOrganizationMembersAsync(organization.OrganizationId)
                : [];
            BuildUsersPage();
        }
        catch (StockWiseApiException error)
        {
            var root = BeginPage(UsersPage, "User Management", "Manage organization members and invitations.");
            root.Children.Add(new TextBlock { Text = error.Message, TextWrapping = TextWrapping.Wrap });
        }
    }

    private void BuildUsersPage()
    {
        var organization = RequireOrganization();
        var root = BeginPage(
            UsersPage,
            "User Management",
            $"Members and invitations for {organization.OrganizationName}.");
        var isManager = organization.Role.Equals("owner", StringComparison.OrdinalIgnoreCase)
            || organization.Role.Equals("manager", StringComparison.OrdinalIgnoreCase);
        if (!isManager)
        {
            var staffActions = new WrapPanel();
            root.Children.Add(staffActions);
            AddButton(staffActions, "Leave organization", async (_, _) => await LeaveOrganizationAsync());
            root.Children.Add(new TextBlock
            {
                Text = "Roles & Permissions\n\nStaff can view inventory, create sales, and receive purchase orders. Contact an Owner or Manager to request membership changes.",
                TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 10, 0, 0)
            });
            return;
        }

        var actions = new WrapPanel();
        root.Children.Add(actions);
        AddButton(actions, "Invite user", async (_, _) => await InviteMemberAsync(), true);
        var grid = CreateDataGrid();
        var memberRowStyle = new Style(
            typeof(DataGridRow),
            Application.Current.FindResource(typeof(DataGridRow)) as Style);
        memberRowStyle.Setters.Add(new Setter(DataGridRow.CursorProperty, System.Windows.Input.Cursors.Hand));
        memberRowStyle.Setters.Add(new Setter(DataGridRow.BorderThicknessProperty, new Thickness(2, 0, 0, 0)));
        memberRowStyle.Setters.Add(new Setter(DataGridRow.BorderBrushProperty, System.Windows.Media.Brushes.Transparent));
        memberRowStyle.Triggers.Add(new Trigger
        {
            Property = DataGridRow.IsMouseOverProperty,
            Value = true,
            Setters =
            {
                new Setter(DataGridRow.BackgroundProperty,
                    new System.Windows.Media.SolidColorBrush(System.Windows.Media.Color.FromArgb(0x40, 0xE0, 0x7A, 0x2E))),
                new Setter(DataGridRow.BorderBrushProperty,
                    Application.Current.FindResource("AccentBrush"))
            }
        });
        memberRowStyle.Triggers.Add(new Trigger
        {
            Property = DataGridRow.IsSelectedProperty,
            Value = true,
            Setters =
            {
                new Setter(DataGridRow.BackgroundProperty,
                    new System.Windows.Media.SolidColorBrush(System.Windows.Media.Color.FromArgb(0x68, 0xE0, 0x7A, 0x2E))),
                new Setter(DataGridRow.BorderBrushProperty,
                    Application.Current.FindResource("AccentBrush"))
            }
        });
        grid.RowStyle = memberRowStyle;
        AddColumn(grid, "NAME", nameof(OrganizationMemberInfo.FullName));
        AddColumn(grid, "EMAIL", nameof(OrganizationMemberInfo.Email));
        AddColumn(grid, "ROLE", nameof(OrganizationMemberInfo.Role));
        AddColumn(grid, "STATUS", nameof(OrganizationMemberInfo.Status));
        AddColumn(grid, "PRESENCE", nameof(OrganizationMemberInfo.OnlineStatus));
        var selectionActions = new List<Button>();
        if (organization.Role.Equals("owner", StringComparison.OrdinalIgnoreCase))
        {
            var changeRoleButton = AddButton(actions, "Change role", async (_, _) =>
            {
                if (grid.SelectedItem is OrganizationMemberInfo member)
                {
                    await ChangeMemberRoleAsync(member);
                }
                else
                {
                    SetWorkspaceStatus("Select a member first.");
                }
            });
            selectionActions.Add(changeRoleButton);
        }
        var removeMemberButton = AddButton(actions, "Remove member", async (_, _) =>
        {
            if (grid.SelectedItem is OrganizationMemberInfo member)
            {
                await RemoveMemberAsync(member);
            }
            else
            {
                SetWorkspaceStatus("Select a member first.");
            }
        });
        selectionActions.Add(removeMemberButton);
        foreach (var button in selectionActions)
        {
            button.Visibility = Visibility.Collapsed;
        }
        grid.SelectionChanged += (_, _) =>
        {
            var hasSelection = grid.SelectedItem is OrganizationMemberInfo;
            foreach (var button in selectionActions)
            {
                button.Visibility = hasSelection ? Visibility.Visible : Visibility.Collapsed;
            }
        };
        var stats = new UniformGrid { Columns = 4, Margin = new Thickness(0, 8, 0, 10) };
        root.Children.Add(stats);
        AddDashboardCard(stats, "TOTAL USERS", _organizationMembers.Count.ToString("N0"), "Organization members");
        AddDashboardCard(stats, "OWNERS", _organizationMembers.Count(member =>
            member.Role.Equals("owner", StringComparison.OrdinalIgnoreCase)).ToString("N0"), "Account owners");
        AddDashboardCard(stats, "MANAGERS", _organizationMembers.Count(member =>
            member.Role.Equals("manager", StringComparison.OrdinalIgnoreCase)).ToString("N0"), "Can manage the workspace");
        AddDashboardCard(stats, "STAFF", _organizationMembers.Count(member =>
            member.Role.Equals("staff", StringComparison.OrdinalIgnoreCase)).ToString("N0"), "Inventory and sales access");

        var filters = new Grid { Margin = new Thickness(0, 0, 0, 8) };
        filters.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        filters.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(170) });
        filters.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        root.Children.Add(filters);
        var search = new TextBox
        {
            Height = 36,
            Margin = new Thickness(0, 0, 8, 0),
            Padding = new Thickness(10, 0, 10, 0),
            VerticalContentAlignment = VerticalAlignment.Center,
            ToolTip = "Search by name or email"
        };
        filters.Children.Add(search);
        var roleFilter = new ComboBox
        {
            ItemsSource = new[] { "All roles", "owner", "manager", "staff" },
            SelectedIndex = 0,
            Height = 36,
            Margin = new Thickness(0, 0, 8, 0)
        };
        Grid.SetColumn(roleFilter, 1);
        filters.Children.Add(roleFilter);
        var clearFilters = new Button
        {
            Content = "Clear filters",
            Padding = new Thickness(10, 0, 10, 0),
            MinHeight = 36
        };
        Grid.SetColumn(clearFilters, 2);
        filters.Children.Add(clearFilters);

        var membersCard = new StackPanel();
        var memberListCard = CreateWorkspaceCard(membersCard);
        root.Children.Add(memberListCard);
        grid.MinHeight = 0;
        grid.MaxHeight = 420;
        root.PreviewMouseDown += (_, args) =>
        {
            var source = args.OriginalSource as DependencyObject;
            var clickedRow = ItemsControl.ContainerFromElement(grid, source) is DataGridRow;
            var clickedAction = selectionActions.Any(button => IsInsideElement(source, button));
            if (!clickedRow && !clickedAction)
            {
                grid.UnselectAll();
            }
        };
        membersCard.Children.Add(grid);
        var footer = new DockPanel { Margin = new Thickness(0, 2, 0, 0) };
        membersCard.Children.Add(footer);
        var pageLabel = new TextBlock
        {
            Foreground = System.Windows.Media.Brushes.LightGray,
            VerticalAlignment = VerticalAlignment.Center
        };
        footer.Children.Add(pageLabel);
        var pageActions = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right
        };
        DockPanel.SetDock(pageActions, Dock.Right);
        footer.Children.Add(pageActions);
        var pageNumber = 1;
        const int pageSize = 10;
        var previousPage = new Button
        {
            Content = "Previous",
            Padding = new Thickness(10, 5, 10, 5),
            Margin = new Thickness(0, 0, 6, 0)
        };
        var nextPage = new Button
        {
            Content = "Next",
            Padding = new Thickness(10, 5, 10, 5)
        };
        pageActions.Children.Add(previousPage);
        pageActions.Children.Add(nextPage);

        void ApplyMemberFilters()
        {
            var query = search.Text.Trim();
            var selectedRole = roleFilter.SelectedItem?.ToString();
            var filtered = _organizationMembers.Where(member =>
                    (query.Length == 0
                     || member.FullName.Contains(query, StringComparison.OrdinalIgnoreCase)
                     || member.Email.Contains(query, StringComparison.OrdinalIgnoreCase))
                    && (selectedRole is null || selectedRole == "All roles"
                        || member.Role.Equals(selectedRole, StringComparison.OrdinalIgnoreCase)))
                .ToList();
            var pageCount = Math.Max(1, (int)Math.Ceiling(filtered.Count / (double)pageSize));
            pageNumber = Math.Min(pageNumber, pageCount);
            var start = (pageNumber - 1) * pageSize;
            var visible = filtered.Skip(start).Take(pageSize).ToList();
            grid.ItemsSource = visible;
            pageLabel.Text = filtered.Count == 0
                ? "No users match these filters."
                : $"Showing {start + 1}-{start + visible.Count} of {filtered.Count} users";
            previousPage.IsEnabled = pageNumber > 1;
            nextPage.IsEnabled = pageNumber < pageCount;
            pageActions.Visibility = pageCount > 1 ? Visibility.Visible : Visibility.Collapsed;
        }

        search.TextChanged += (_, _) =>
        {
            pageNumber = 1;
            ApplyMemberFilters();
        };
        roleFilter.SelectionChanged += (_, _) =>
        {
            pageNumber = 1;
            ApplyMemberFilters();
        };
        clearFilters.Click += (_, _) =>
        {
            search.Clear();
            roleFilter.SelectedIndex = 0;
            pageNumber = 1;
            ApplyMemberFilters();
        };
        previousPage.Click += (_, _) =>
        {
            pageNumber--;
            ApplyMemberFilters();
        };
        nextPage.Click += (_, _) =>
        {
            pageNumber++;
            ApplyMemberFilters();
        };
        ApplyMemberFilters();

        var permissions = new StackPanel();
        permissions.Children.Add(new TextBlock
        {
            Text = "Roles & Permissions",
            FontSize = 16,
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 16, 0, 3)
        });
        permissions.Children.Add(new TextBlock
        {
            Text = "What each role can do in StockWise.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            FontSize = 11,
            Margin = new Thickness(0, 0, 0, 8)
        });
        var permissionGrid = CreateDataGrid();
        permissionGrid.MinHeight = 245;
        AddColumn(permissionGrid, "PERMISSION", "Permission", width: new DataGridLength(2, DataGridLengthUnitType.Star));
        AddColumn(permissionGrid, "STAFF", "Staff");
        AddColumn(permissionGrid, "MANAGER", "Manager");
        AddColumn(permissionGrid, "OWNER", "Owner");
        permissionGrid.ItemsSource = new[]
        {
            new { Permission = "View dashboard", Staff = "Yes", Manager = "Yes", Owner = "Yes" },
            new { Permission = "Manage stock and inventory", Staff = "Limited", Manager = "Full", Owner = "Full" },
            new { Permission = "View reports and export data", Staff = "—", Manager = "Full", Owner = "Full" },
            new { Permission = "Invite and remove members", Staff = "—", Manager = "Limited", Owner = "Full" },
            new { Permission = "Change roles and organization settings", Staff = "—", Manager = "—", Owner = "Full" },
            new { Permission = "Transfer ownership or delete organization", Staff = "—", Manager = "—", Owner = "Full" }
        };
        permissions.Children.Add(permissionGrid);
        root.Children.Add(CreateWorkspaceCard(permissions, new Thickness(0, 8, 0, 0)));
    }

    private async Task InviteMemberAsync()
    {
        var organization = RequireOrganization();
        var roles = organization.Role.Equals("owner", StringComparison.OrdinalIgnoreCase)
            ? new[] { "manager", "staff" }
            : new[] { "staff" };
        var dialog = new Window
        {
            Title = "Add User",
            Owner = this,
            Width = 430,
            MinHeight = 320,
            MaxHeight = 460,
            SizeToContent = SizeToContent.Height,
            ResizeMode = ResizeMode.NoResize,
            WindowStartupLocation = WindowStartupLocation.CenterOwner
        };
        var panel = new StackPanel { Margin = new Thickness(22) };
        dialog.Content = panel;
        panel.Children.Add(new TextBlock
        {
            Text = "Add User",
            FontSize = 20,
            FontWeight = FontWeights.SemiBold
        });
        panel.Children.Add(new TextBlock
        {
            Text = "Invite by email, even if they haven’t signed up yet. They’ll see the invitation in StockWise after registering with this email.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 4, 0, 10)
        });
        panel.Children.Add(new TextBlock
        {
            Text = "EMAIL ADDRESS",
            FontSize = 10,
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 0, 0, 4)
        });
        var emailInput = new TextBox
        {
            MinHeight = 34,
            Height = 36,
            Padding = new Thickness(8, 5, 8, 5)
        };
        panel.Children.Add(emailInput);
        panel.Children.Add(new TextBlock
        {
            Text = "ROLE",
            FontSize = 10,
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 8, 0, 4)
        });
        var rolePicker = new ComboBox
        {
            ItemsSource = roles,
            SelectedIndex = roles.Length - 1,
            MinHeight = 34,
            Height = 36
        };
        panel.Children.Add(rolePicker);
        var roleDescription = new TextBlock
        {
            Text = roles[^1] == "staff"
                ? "Manages stock and may leave the organization, but cannot manage users."
                : "Manages organization settings and Staff. Cannot manage the Owner or other Managers.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            FontSize = 10,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 6, 0, 0)
        };
        panel.Children.Add(roleDescription);
        rolePicker.SelectionChanged += (_, _) =>
        {
            roleDescription.Text = rolePicker.SelectedItem?.ToString() == "manager"
                ? "Manages organization settings and Staff. Cannot manage the Owner or other Managers."
                : "Manages stock and may leave the organization, but cannot manage users.";
        };
        var errorText = new TextBlock
        {
            Foreground = System.Windows.Media.Brushes.OrangeRed,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 6, 0, 0),
            MinHeight = 18
        };
        panel.Children.Add(errorText);
        var actions = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 10, 0, 0)
        };
        panel.Children.Add(actions);
        var cancel = new Button
        {
            Content = "Cancel",
            Margin = new Thickness(0, 0, 8, 0),
            Padding = new Thickness(12, 7, 12, 7)
        };
        cancel.Click += (_, _) => dialog.Close();
        actions.Children.Add(cancel);
        var send = new Button
        {
            Content = "Send invitation",
            Style = (Style)Application.Current.FindResource("PrimaryButton"),
            Padding = new Thickness(12, 7, 12, 7)
        };
        actions.Children.Add(send);
        send.Click += async (_, _) =>
        {
            var email = emailInput.Text.Trim().ToLowerInvariant();
            var separator = email.IndexOf('@');
            if (separator <= 0
                || separator == email.Length - 1
                || !email[(separator + 1)..].Contains(".", StringComparison.Ordinal))
            {
                errorText.Text = "Enter a valid email address.";
                return;
            }
            if (_organizationMembers.Any(member =>
                member.Email.Equals(email, StringComparison.OrdinalIgnoreCase)))
            {
                errorText.Text = "This email already belongs to a member or has a pending invite.";
                return;
            }
            if (rolePicker.SelectedItem is not string role || !roles.Contains(role))
            {
                errorText.Text = "You can't assign that role.";
                return;
            }

            errorText.Text = "";
            send.IsEnabled = false;
            send.Content = "Sending…";
            try
            {
                await _apiClient!.InviteOrganizationMemberAsync(
                    organization.OrganizationId,
                    email,
                    role);
                dialog.Close();
                await LoadUsersPageAsync();
                SetWorkspaceStatus($"Invitation sent to {email}.");
            }
            catch (StockWiseApiException error)
            {
                errorText.Text = error.Message;
            }
            finally
            {
                send.IsEnabled = true;
                send.Content = "Send invitation";
            }
        };
        dialog.Loaded += (_, _) => emailInput.Focus();
        dialog.ShowDialog();
    }

    private async Task ChangeMemberRoleAsync(OrganizationMemberInfo member)
    {
        if (member.Role.Equals("owner", StringComparison.OrdinalIgnoreCase))
        {
            SetWorkspaceStatus("Ownership transfers are managed from organization settings.");
            return;
        }
        var role = PromptText("Change member role", $"Role for {member.Email} (manager or staff):", member.Role.ToLowerInvariant())
            ?.Trim().ToLowerInvariant();
        if (role is not ("manager" or "staff"))
        {
            if (role is not null) SetWorkspaceStatus("Choose manager or staff.");
            return;
        }
        if (role == member.Role.Trim().ToLowerInvariant())
        {
            SetWorkspaceStatus($"{member.Email} already has the {role} role.");
            return;
        }

        try
        {
            await _apiClient!.ChangeOrganizationMemberRoleAsync(
                RequireOrganization().OrganizationId, member.Email, role);
            await LoadUsersPageAsync();
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(error.Message);
        }
    }

    private async Task RemoveMemberAsync(OrganizationMemberInfo member)
    {
        if (member.Role.Equals("owner", StringComparison.OrdinalIgnoreCase)
            || MessageBox.Show(this, $"Remove {member.Email} from this organization?",
                "Remove member", MessageBoxButton.YesNo, MessageBoxImage.Warning) != MessageBoxResult.Yes)
        {
            return;
        }
        try
        {
            await _apiClient!.RemoveOrganizationMemberAsync(
                RequireOrganization().OrganizationId, member.Email);
            await LoadUsersPageAsync();
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(error.Message);
        }
    }

    private async Task ShowInvitationsAsync()
    {
        await ShowNotificationsAsync();
    }

    private async Task LeaveOrganizationAsync()
    {
        var organization = RequireOrganization();
        if (organization.Role.Equals("owner", StringComparison.OrdinalIgnoreCase))
        {
            SetWorkspaceStatus("Transfer organization ownership before leaving.");
            return;
        }
        if (MessageBox.Show(this, $"Leave {organization.OrganizationName}?",
                "Leave organization", MessageBoxButton.YesNo, MessageBoxImage.Warning) != MessageBoxResult.Yes)
        {
            return;
        }
        try
        {
            await _apiClient!.LeaveOrganizationAsync(organization.OrganizationId);
            await LoadOrganizationsAsync(_account!.Email);
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(error.Message);
        }
    }
}
