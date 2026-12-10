using System.Windows;
using System.Windows.Controls;
using StockWise.Desktop.Models;
using StockWise.Desktop.Services;

namespace StockWise.Desktop;

public partial class MainWindow
{
    private async Task CompleteSignInAsync(LoginResponse response, string email)
    {
        if (response.User is null || string.IsNullOrWhiteSpace(response.AccessToken))
        {
            LoginMessage.Text = "The server did not return a signed-in account and access token.";
            TwoFactorMessage.Text = LoginMessage.Text;
            return;
        }

        _account = response.User;
        if (RememberMeCheckBox.IsChecked == true)
        {
            var lifetime = response.ExpiresIn > 0 ? response.ExpiresIn : 7 * 24 * 60 * 60;
            RememberedSessionStore.Save(new RememberedSession(
                email.Trim().ToLowerInvariant(),
                response.AccessToken,
                DateTimeOffset.UtcNow.AddSeconds(lifetime)));
        }
        else
        {
            RememberedSessionStore.Clear();
        }
        _challengeToken = null;
        PasswordBox.Clear();
        TwoFactorCodeBox.Clear();
        EmailBox.Text = email;
        LoginMessage.Text = "";
        TwoFactorMessage.Text = "";
        TwoFactorPanel.Visibility = Visibility.Collapsed;
        RegistrationPanel.Visibility = Visibility.Collapsed;
        RegistrationVerifyPanel.Visibility = Visibility.Collapsed;
        SignInPanel.Visibility = Visibility.Visible;
        LoginView.Visibility = Visibility.Visible;
        OrganizationSetupView.Visibility = Visibility.Collapsed;
        await LoadOrganizationsAsync(email);
    }

    private async Task LoadOrganizationsAsync(string email, int? preferredOrganizationId = null)
    {
        if (_apiClient is null)
        {
            throw new StockWiseApiException("The API connection is unavailable. Sign in again.");
        }

        try
        {
            var organizations = await _apiClient.GetOrganizationsAsync(email);
            _organizations = organizations;
            if (organizations.Count == 0)
            {
                _activeOrganization = null;
                SetNotificationBadge(0);
                OrganizationComboBox.ItemsSource = null;
                OrganizationComboBox.Visibility = Visibility.Collapsed;
                DashboardNavButton.Visibility = Visibility.Collapsed;
                InventoryNavButton.Visibility = Visibility.Collapsed;
                OrdersNavButton.Visibility = Visibility.Collapsed;
                SalesNavButton.Visibility = Visibility.Collapsed;
                ReportsNavButton.Visibility = Visibility.Collapsed;
                UsersNavButton.Visibility = Visibility.Collapsed;
                SettingsNavButton.Visibility = Visibility.Visible;
                TopBarUserName.Text = _account?.Name ?? email;
                TopBarUserRole.Text = "Create or join an organization";
                TopBarInitials.Text = string.IsNullOrWhiteSpace(_account?.Name)
                    ? email[..1].ToUpperInvariant()
                    : _account.Name.Trim()[..1].ToUpperInvariant();
                SettingsEmailBox.Text = email;
                LoginView.Visibility = Visibility.Collapsed;
                OrganizationSetupView.Visibility = Visibility.Collapsed;
                WorkspaceView.Visibility = Visibility.Visible;
                _activePage = "Settings";
                ShowWorkspacePage(SettingsPage);
                await LoadSettingsPageAsync();
                WorkspaceStatus.Text = "Create or join an organization to unlock the workspace.";
                return;
            }

            DashboardNavButton.Visibility = Visibility.Visible;
            InventoryNavButton.Visibility = Visibility.Visible;
            OrdersNavButton.Visibility = Visibility.Visible;
            SalesNavButton.Visibility = Visibility.Visible;
            ReportsNavButton.Visibility = Visibility.Visible;
            UsersNavButton.Visibility = Visibility.Visible;
            SettingsNavButton.Visibility = Visibility.Visible;
            OrganizationComboBox.Visibility = Visibility.Visible;
            _changingOrganization = true;
            OrganizationComboBox.ItemsSource = organizations;
            var selectedOrganization = organizations.FirstOrDefault(organization =>
                organization.OrganizationId == (preferredOrganizationId ?? _activeOrganization?.OrganizationId))
                ?? organizations[0];
            OrganizationComboBox.SelectedItem = selectedOrganization;
            _changingOrganization = false;
            SidebarUserName.Text = _account?.Name ?? email;
            SidebarUserEmail.Text = email;
            TopBarUserName.Text = _account?.Name ?? email;
            TopBarUserRole.Text = $"{selectedOrganization.Role} · {selectedOrganization.OrganizationName}";
            TopBarInitials.Text = string.IsNullOrWhiteSpace(_account?.Name)
                ? email[..1].ToUpperInvariant()
                : _account.Name.Trim()[..1].ToUpperInvariant();
            SettingsEmailBox.Text = email;
            LoginView.Visibility = Visibility.Collapsed;
            OrganizationSetupView.Visibility = Visibility.Collapsed;
            WorkspaceView.Visibility = Visibility.Visible;
            ShowWorkspacePage(DashboardPage);
            await LoadWorkspaceAsync(selectedOrganization);
        }
        catch (StockWiseApiException error)
        {
            _changingOrganization = false;
            if (LoginView.Visibility == Visibility.Visible)
            {
                LoginMessage.Text = error.Message;
            }
            else
            {
                OrganizationSetupMessage.Text = error.Message;
            }
        }
    }

    private async void CreateOrganizationButton_OnClick(object sender, RoutedEventArgs e)
    {
        OrganizationSetupMessage.Text = "";
        var name = OrganizationNameBox.Text.Trim();
        if (string.IsNullOrWhiteSpace(name))
        {
            OrganizationSetupMessage.Text = "Enter an organization name.";
            return;
        }

        if (_apiClient is null || _account is null)
        {
            OrganizationSetupMessage.Text = "Your sign-in session has expired. Sign in again.";
            return;
        }

        var button = (Button)sender;
        button.IsEnabled = false;
        try
        {
            await _apiClient.CreateOrganizationAsync(_account.Email, name);
            await LoadOrganizationsAsync(_account.Email);
        }
        catch (StockWiseApiException error)
        {
            OrganizationSetupMessage.Text = error.Message;
        }
        finally
        {
            button.IsEnabled = true;
        }
    }

    private async void CreateWorkspaceOrganizationButton_OnClick(object sender, RoutedEventArgs e)
    {
        if (_apiClient is null || _account is null)
        {
            SetWorkspaceStatus("Sign in again to create an organization.");
            return;
        }

        var name = PromptText("Create organization", "Organization name:");
        if (string.IsNullOrWhiteSpace(name))
        {
            if (name is not null)
            {
                SetWorkspaceStatus("Enter an organization name.");
            }
            return;
        }

        if (name.Trim().Length > 120)
        {
            SetWorkspaceStatus("Organization names can be up to 120 characters.");
            return;
        }

        var button = (Button)sender;
        button.IsEnabled = false;
        try
        {
            var organization = await _apiClient.CreateOrganizationAsync(_account.Email, name.Trim());
            await LoadOrganizationsAsync(_account.Email, organization.OrganizationId);
            SetWorkspaceStatus($"Created {organization.OrganizationName}.");
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(error.Message);
        }
        finally
        {
            button.IsEnabled = true;
        }
    }

    private async void ReviewInvitationsButton_OnClick(object sender, RoutedEventArgs e)
    {
        await ShowInvitationsAsync();
    }

    private async void OrganizationComboBox_OnSelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        if (_changingOrganization || OrganizationComboBox.SelectedItem is not OrganizationInfo organization)
        {
            return;
        }

        await LoadWorkspaceAsync(organization);
    }

    private void SignOutButton_OnClick(object sender, RoutedEventArgs e)
    {
        RememberedSessionStore.Clear();
        _organizationLoadVersion++;
        _presenceTimer.Stop();
        _memberLoginOrganizations.Clear();
        _lastUsageAnalyticsViewKey = null;
        _presenceFailureLogged = false;
        _apiClient?.Dispose();
        _apiClient = null;
        _account = null;
        _activeOrganization = null;
        _accountSettings = null;
        ApplyWorkspaceTheme("dark");
        _accountSecurityStatus = null;
        _organizations = [];
        OrganizationComboBox.Visibility = Visibility.Visible;
        DashboardNavButton.Visibility = Visibility.Visible;
        InventoryNavButton.Visibility = Visibility.Visible;
        OrdersNavButton.Visibility = Visibility.Visible;
        SalesNavButton.Visibility = Visibility.Visible;
        ReportsNavButton.Visibility = Visibility.Visible;
        UsersNavButton.Visibility = Visibility.Visible;
        SettingsNavButton.Visibility = Visibility.Visible;
        _inventoryDefaults = null;
        _securityPrivacyPreferences = null;
        _usageAnalyticsEnabled = null;
        _challengeToken = null;
        _registrationEmail = null;
        _products = [];
        _purchaseOrders = [];
        _organizationMembers = [];
        SetNotificationBadge(0);
        _saleCart.Clear();
        _activePage = "Dashboard";
        _workspaceSearchBox = null;
        _workspaceInventoryGrid = null;
        GlobalSearchBox.Clear();
        OrganizationComboBox.ItemsSource = null;
        TopBarUserName.Text = "StockWise account";
        TopBarUserRole.Text = "Workspace member";
        TopBarInitials.Text = "S";
        PasswordBox.Clear();
        TwoFactorCodeBox.Clear();
        LoginMessage.Text = "";
        TwoFactorMessage.Text = "";
        OrganizationSetupMessage.Text = "";
        WorkspaceView.Visibility = Visibility.Collapsed;
        OrganizationSetupView.Visibility = Visibility.Collapsed;
        LoginView.Visibility = Visibility.Visible;
        if (_registrationLayoutActive)
        {
            TransitionAuthenticationLayout(showRegistration: false);
        }
        else
        {
            SetAuthenticationPanels(showRegistration: false);
            EmailBox.Focus();
        }
    }
}
