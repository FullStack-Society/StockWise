using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using StockWise.Desktop.Models;
using StockWise.Desktop.Services;

namespace StockWise.Desktop;

public partial class MainWindow
{
    private async void PasswordBox_OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter)
        {
            e.Handled = true;
            await SignInAsync();
        }
    }

    private async void SignInButton_OnClick(object sender, RoutedEventArgs e) =>
        await SignInAsync();

    private async Task SignInAsync()
    {
        if (_authenticationInProgress)
        {
            return;
        }

        LoginMessage.Text = "";
        var email = EmailBox.Text.Trim();
        var password = PasswordBox.Password;
        if (string.IsNullOrWhiteSpace(email) || string.IsNullOrEmpty(password))
        {
            LoginMessage.Text = "Enter your email and password.";
            return;
        }

        _authenticationInProgress = true;
        SignInButton.IsEnabled = false;
        GoogleSignInButton.IsEnabled = false;
        SignInButton.Content = "Connecting...";
        try
        {
            _apiClient?.Dispose();
            _apiClient = new StockWiseApiClient(ApiServerUrl);
            var result = await _apiClient.LoginAsync(email, password);
            if (result.TwoFactorRequired)
            {
                if (string.IsNullOrWhiteSpace(result.ChallengeToken))
                {
                    LoginMessage.Text = "The server requested verification but did not return a challenge.";
                    return;
                }

                _challengeToken = result.ChallengeToken;
                SignInPanel.Visibility = Visibility.Collapsed;
                TwoFactorPanel.Visibility = Visibility.Visible;
                TwoFactorCodeBox.Focus();
                return;
            }

            await CompleteSignInAsync(result, email);
        }
        catch (Exception error) when (error is StockWiseApiException or ArgumentException)
        {
            LoginMessage.Text = error.Message;
        }
        finally
        {
            _authenticationInProgress = false;
            SignInButton.IsEnabled = true;
            GoogleSignInButton.IsEnabled = true;
            SignInButton.Content = "Sign in";
        }
    }

    private async void GoogleSignInButton_OnClick(object sender, RoutedEventArgs e) =>
        await SignInWithGoogleAsync();

    private void OpenRegistrationButton_OnClick(object sender, RoutedEventArgs e)
    {
        RegistrationMessage.Text = "";
        RegistrationNameBox.Clear();
        RegistrationEmailBox.Clear();
        RegistrationPasswordBox.Clear();
        RegistrationConfirmPasswordBox.Clear();
        SignInPanel.Visibility = Visibility.Collapsed;
        RegistrationPanel.Visibility = Visibility.Visible;
        RegistrationNameBox.Focus();
    }

    private async void CreateAccountButton_OnClick(object sender, RoutedEventArgs e)
    {
        RegistrationMessage.Text = "";
        var name = RegistrationNameBox.Text.Trim();
        var email = RegistrationEmailBox.Text.Trim().ToLowerInvariant();
        var password = RegistrationPasswordBox.Password;
        if (string.IsNullOrWhiteSpace(name) || string.IsNullOrWhiteSpace(email))
        {
            RegistrationMessage.Text = "Enter your name and Gmail address.";
            return;
        }

        if (password.Length < 8 || password.Length > 128
            || !password.Any(character => character is >= 'A' and <= 'Z')
            || !password.Any(character =>
                !(character is >= 'A' and <= 'Z')
                && !(character is >= 'a' and <= 'z')
                && !(character is >= '0' and <= '9')))
        {
            RegistrationMessage.Text =
                "Use 8 to 128 characters, including a capital letter and a special character.";
            return;
        }

        if (!string.Equals(password, RegistrationConfirmPasswordBox.Password, StringComparison.Ordinal))
        {
            RegistrationMessage.Text = "The passwords do not match.";
            return;
        }

        CreateAccountButton.IsEnabled = false;
        CreateAccountButton.Content = "Sending verification...";
        try
        {
            _apiClient?.Dispose();
            _apiClient = new StockWiseApiClient(ApiServerUrl);
            await _apiClient.StartRegistrationAsync(name, email, password);
            _registrationEmail = email;
            RegistrationVerifyDescription.Text =
                $"Enter the 8-digit code sent to {email}. Your account will be created after Gmail is verified.";
            RegistrationCodeBox.Clear();
            RegistrationVerifyMessage.Text = "";
            RegistrationPanel.Visibility = Visibility.Collapsed;
            RegistrationVerifyPanel.Visibility = Visibility.Visible;
            RegistrationCodeBox.Focus();
        }
        catch (Exception error) when (error is StockWiseApiException or ArgumentException)
        {
            RegistrationMessage.Text = error.Message;
        }
        finally
        {
            CreateAccountButton.IsEnabled = true;
            CreateAccountButton.Content = "Create account";
        }
    }

    private async void VerifyRegistrationButton_OnClick(object sender, RoutedEventArgs e)
    {
        RegistrationVerifyMessage.Text = "";
        var code = new string(RegistrationCodeBox.Text.Where(char.IsDigit).Take(8).ToArray());
        if (string.IsNullOrWhiteSpace(_registrationEmail) || code.Length != 8)
        {
            RegistrationVerifyMessage.Text = "Enter the 8-digit code sent to your Gmail inbox.";
            return;
        }

        if (_apiClient is null)
        {
            RegistrationVerifyMessage.Text = "Your registration session expired. Start again.";
            return;
        }

        var button = (Button)sender;
        button.IsEnabled = false;
        try
        {
            var result = await _apiClient.VerifyRegistrationAsync(_registrationEmail, code);
            await CompleteSignInAsync(result, _registrationEmail);
            _registrationEmail = null;
        }
        catch (StockWiseApiException error)
        {
            RegistrationVerifyMessage.Text = error.Message;
        }
        finally
        {
            button.IsEnabled = true;
        }
    }

    private async void ResendRegistrationCodeButton_OnClick(object sender, RoutedEventArgs e)
    {
        RegistrationVerifyMessage.Text = "";
        if (string.IsNullOrWhiteSpace(_registrationEmail) || _apiClient is null)
        {
            RegistrationVerifyMessage.Text = "Your registration session expired. Start again.";
            return;
        }

        ResendRegistrationCodeButton.IsEnabled = false;
        try
        {
            var result = await _apiClient.ResendRegistrationCodeAsync(_registrationEmail);
            RegistrationVerifyMessage.Text = result.Message;
        }
        catch (StockWiseApiException error)
        {
            RegistrationVerifyMessage.Text = error.Message;
        }
        finally
        {
            ResendRegistrationCodeButton.IsEnabled = true;
        }
    }

    private void BackToRegistrationButton_OnClick(object sender, RoutedEventArgs e)
    {
        RegistrationVerifyPanel.Visibility = Visibility.Collapsed;
        RegistrationPanel.Visibility = Visibility.Visible;
        RegistrationVerifyMessage.Text = "";
    }

    private async Task SignInWithGoogleAsync()
    {
        if (_authenticationInProgress)
        {
            return;
        }

        LoginMessage.Text = "";
        _authenticationInProgress = true;
        SignInButton.IsEnabled = false;
        GoogleSignInButton.IsEnabled = false;
        EmailBox.IsEnabled = false;
        PasswordBox.IsEnabled = false;
        GoogleSignInButton.Content = "Connecting to Google...";
        try
        {
            _apiClient?.Dispose();
            var apiClient = new StockWiseApiClient(ApiServerUrl);
            _apiClient = apiClient;
            var googleConfig = await apiClient.GetGoogleDesktopClientConfigAsync();

            if (string.IsNullOrWhiteSpace(googleConfig.ClientId))
            {
                LoginMessage.Text =
                    "Google sign-in isn't configured on the API. Set GOOGLE_DESKTOP_CLIENT_ID in the API server's .env file and restart the API.";
                return;
            }

            if (!googleConfig.TokenExchangeConfigured)
            {
                LoginMessage.Text =
                    "Google sign-in needs GOOGLE_DESKTOP_CLIENT_SECRET in the API server's .env file. Add the Desktop OAuth client secret and restart the API.";
                return;
            }

            var clientId = googleConfig.ClientId;
            var credential = await new GoogleOAuthClient(clientId, apiClient).AuthenticateAsync();
            var result = await apiClient.LoginWithGoogleAsync(
                credential.IdToken,
                credential.Nonce);

            if (result.RegistrationRequired)
            {
                LoginMessage.Text =
                    "No StockWise account is linked to this Google account. Create an account here first, then try Google sign-in again.";
                return;
            }

            if (result.TwoFactorRequired)
            {
                if (string.IsNullOrWhiteSpace(result.ChallengeToken))
                {
                    LoginMessage.Text = "The server requested verification but did not return a challenge.";
                    return;
                }

                EmailBox.Text = credential.Email;
                _challengeToken = result.ChallengeToken;
                SignInPanel.Visibility = Visibility.Collapsed;
                TwoFactorPanel.Visibility = Visibility.Visible;
                TwoFactorCodeBox.Focus();
                return;
            }

            await CompleteSignInAsync(result, credential.Email);
        }
        catch (Exception error) when (error is GoogleOAuthException
            or StockWiseApiException or ArgumentException)
        {
            LoginMessage.Text = error.Message;
        }
        finally
        {
            _authenticationInProgress = false;
            SignInButton.IsEnabled = true;
            GoogleSignInButton.IsEnabled = true;
            EmailBox.IsEnabled = true;
            PasswordBox.IsEnabled = true;
            GoogleSignInButton.Content = "Continue with Google";
        }
    }

    private async void TwoFactorCodeBox_OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter)
        {
            e.Handled = true;
            await VerifyTwoFactorAsync();
        }
    }

    private async void VerifyTwoFactorButton_OnClick(object sender, RoutedEventArgs e) =>
        await VerifyTwoFactorAsync();

    private async Task VerifyTwoFactorAsync()
    {
        TwoFactorMessage.Text = "";
        if (_apiClient is null || string.IsNullOrWhiteSpace(_challengeToken))
        {
            TwoFactorMessage.Text = "Your sign-in challenge has expired. Start again.";
            return;
        }

        try
        {
            var result = await _apiClient.VerifyTwoFactorAsync(
                _challengeToken,
                TwoFactorCodeBox.Text.Trim());
            await CompleteSignInAsync(result, EmailBox.Text.Trim());
        }
        catch (StockWiseApiException error)
        {
            TwoFactorMessage.Text = error.Message;
        }
    }

    private void BackToSignInButton_OnClick(object sender, RoutedEventArgs e)
    {
        _challengeToken = null;
        _registrationEmail = null;
        TwoFactorCodeBox.Clear();
        TwoFactorMessage.Text = "";
        TwoFactorPanel.Visibility = Visibility.Collapsed;
        RegistrationPanel.Visibility = Visibility.Collapsed;
        RegistrationVerifyPanel.Visibility = Visibility.Collapsed;
        SignInPanel.Visibility = Visibility.Visible;
        PasswordBox.Clear();
        PasswordBox.Focus();
    }
}
