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

    private async Task LoadOrganizationsAsync(string email)
    {
        if (_apiClient is null)
        {
            throw new StockWiseApiException("The API connection is unavailable. Sign in again.");
        }

        try
        {
            var organizations = await _apiClient.GetOrganizationsAsync(email);
            if (organizations.Count == 0)
            {
                LoginView.Visibility = Visibility.Collapsed;
                WorkspaceView.Visibility = Visibility.Collapsed;
                OrganizationSetupView.Visibility = Visibility.Visible;
                OrganizationNameBox.Focus();
                return;
            }

            _changingOrganization = true;
            OrganizationComboBox.ItemsSource = organizations;
            OrganizationComboBox.SelectedItem = organizations[0];
            _changingOrganization = false;
            SidebarUserName.Text = _account?.Name ?? email;
            SidebarUserEmail.Text = email;
            SettingsEmailBox.Text = email;
            LoginView.Visibility = Visibility.Collapsed;
            OrganizationSetupView.Visibility = Visibility.Collapsed;
            WorkspaceView.Visibility = Visibility.Visible;
            ShowWorkspacePage(DashboardPage);
            await LoadWorkspaceAsync(organizations[0]);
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
        _organizationLoadVersion++;
        _apiClient?.Dispose();
        _apiClient = null;
        _account = null;
        _challengeToken = null;
        _registrationEmail = null;
        _products = [];
        OrganizationComboBox.ItemsSource = null;
        PasswordBox.Clear();
        TwoFactorCodeBox.Clear();
        LoginMessage.Text = "";
        TwoFactorMessage.Text = "";
        OrganizationSetupMessage.Text = "";
        WorkspaceView.Visibility = Visibility.Collapsed;
        OrganizationSetupView.Visibility = Visibility.Collapsed;
        LoginView.Visibility = Visibility.Visible;
        TwoFactorPanel.Visibility = Visibility.Collapsed;
        RegistrationPanel.Visibility = Visibility.Collapsed;
        RegistrationVerifyPanel.Visibility = Visibility.Collapsed;
        SignInPanel.Visibility = Visibility.Visible;
        EmailBox.Focus();
    }
}
