using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using StockWise.Desktop.Models;
using StockWise.Desktop.Services;

namespace StockWise.Desktop;

public partial class MainWindow
{
    private bool _syncingPasswordInputs;
    private bool _registrationLayoutActive;
    private bool _authLayoutTransitionInProgress;
    private string? _pendingGoogleRegistrationCredential;
    private string? _pendingGoogleRegistrationNonce;
    private string? _pendingGoogleRegistrationEmail;
    private CancellationTokenSource? _googleSignInCancellation;

    private void TransitionAuthenticationLayout(bool showRegistration)
    {
        if (_authLayoutTransitionInProgress
            || _registrationLayoutActive == showRegistration)
        {
            return;
        }

        var distance = LoginView.ColumnDefinitions[0].ActualWidth;
        if (distance <= 0)
        {
            SetAuthenticationPanels(showRegistration);
            Grid.SetColumn(AuthenticationBrandPanel, showRegistration ? 1 : 0);
            Grid.SetColumn(AuthenticationFormPanel, showRegistration ? 0 : 1);
            SignInBrandContent.Visibility =
                showRegistration ? Visibility.Collapsed : Visibility.Visible;
            RegistrationBrandContent.Visibility =
                showRegistration ? Visibility.Visible : Visibility.Collapsed;
            _registrationLayoutActive = showRegistration;
            FocusAuthenticationPanel(showRegistration);
            return;
        }

        _authLayoutTransitionInProgress = true;
        AuthenticationBrandPanel.IsHitTestVisible = false;
        AuthenticationFormPanel.IsHitTestVisible = false;

        var brandTransform = (TranslateTransform)AuthenticationBrandPanel.RenderTransform;
        var formTransform = (TranslateTransform)AuthenticationFormPanel.RenderTransform;
        var cardTransform = (TranslateTransform)AuthenticationCardBorder.RenderTransform;
        var duration = TimeSpan.FromMilliseconds(260);

        void AnimateTransform(TranslateTransform transform, double offset, Action completed)
        {
            var animation = new DoubleAnimation(offset, duration)
            {
                EasingFunction = new QuadraticEase { EasingMode = EasingMode.EaseInOut },
                FillBehavior = FillBehavior.HoldEnd
            };
            animation.Completed += (_, _) =>
            {
                transform.BeginAnimation(TranslateTransform.XProperty, null);
                transform.X = offset;
                completed();
            };
            transform.BeginAnimation(TranslateTransform.XProperty, animation);
        }

        void FinishTransition(bool registration)
        {
            Panel.SetZIndex(AuthenticationBrandPanel, 0);
            Panel.SetZIndex(AuthenticationFormPanel, 0);
            AuthenticationBrandPanel.IsHitTestVisible = true;
            AuthenticationFormPanel.IsHitTestVisible = true;
            _registrationLayoutActive = registration;
            _authLayoutTransitionInProgress = false;
            FocusAuthenticationPanel(registration);
        }

        if (showRegistration)
        {
            AnimateTransform(cardTransform, distance, () =>
            {
                AuthenticationCardBorder.Visibility = Visibility.Collapsed;
                cardTransform.X = 0;
                SetAuthenticationPanels(showRegistration: true);

                Panel.SetZIndex(AuthenticationBrandPanel, 2);
                Panel.SetZIndex(AuthenticationFormPanel, 0);
                AnimateTransform(brandTransform, distance, () =>
                {
                    Grid.SetColumn(AuthenticationBrandPanel, 1);
                    brandTransform.X = 0;
                    SignInBrandContent.Visibility = Visibility.Collapsed;
                    RegistrationBrandContent.Visibility = Visibility.Visible;

                    Grid.SetColumn(AuthenticationFormPanel, 0);
                    formTransform.X = -distance;
                    Panel.SetZIndex(AuthenticationBrandPanel, 0);
                    Panel.SetZIndex(AuthenticationFormPanel, 2);
                    AuthenticationCardBorder.Visibility = Visibility.Visible;
                    AnimateTransform(formTransform, 0, () => FinishTransition(registration: true));
                });
            });
            return;
        }

        AnimateTransform(formTransform, -distance, () =>
        {
            AuthenticationCardBorder.Visibility = Visibility.Collapsed;
            SetAuthenticationPanels(showRegistration: false);

            Panel.SetZIndex(AuthenticationBrandPanel, 2);
            Panel.SetZIndex(AuthenticationFormPanel, 0);
            AnimateTransform(brandTransform, -distance, () =>
            {
                Grid.SetColumn(AuthenticationBrandPanel, 0);
                brandTransform.X = 0;
                RegistrationBrandContent.Visibility = Visibility.Collapsed;
                SignInBrandContent.Visibility = Visibility.Visible;

                Grid.SetColumn(AuthenticationFormPanel, 1);
                formTransform.X = distance;
                Panel.SetZIndex(AuthenticationBrandPanel, 0);
                Panel.SetZIndex(AuthenticationFormPanel, 2);
                AuthenticationCardBorder.Visibility = Visibility.Visible;
                AnimateTransform(formTransform, 0, () => FinishTransition(registration: false));
            });
        });
    }

    private void SetAuthenticationPanels(bool showRegistration)
    {
        TwoFactorPanel.Visibility = Visibility.Collapsed;
        RegistrationPanel.Visibility = showRegistration ? Visibility.Visible : Visibility.Collapsed;
        GooglePasswordSetupPanel.Visibility = Visibility.Collapsed;
        RegistrationVerifyPanel.Visibility = Visibility.Collapsed;
        ForgotPasswordPanel.Visibility = Visibility.Collapsed;
        ResetPasswordPanel.Visibility = Visibility.Collapsed;
        SignInPanel.Visibility = showRegistration ? Visibility.Collapsed : Visibility.Visible;

        if (!showRegistration)
        {
            PasswordBox.Clear();
        }
    }

    private void FocusAuthenticationPanel(bool showRegistration)
    {
        if (showRegistration)
        {
            RegistrationFirstNameBox.Focus();
        }
        else
        {
            PasswordBox.Focus();
        }
    }

    private void PasswordBox_OnPasswordChanged(object sender, RoutedEventArgs e)
    {
        if (_syncingPasswordInputs
            || sender is not PasswordBox passwordBox
            || passwordBox.Tag is not TextBox visiblePasswordBox)
        {
            return;
        }

        _syncingPasswordInputs = true;
        visiblePasswordBox.Text = passwordBox.Password;
        _syncingPasswordInputs = false;
    }

    private void VisiblePasswordBox_OnTextChanged(object sender, TextChangedEventArgs e)
    {
        if (_syncingPasswordInputs
            || sender is not TextBox visiblePasswordBox
            || visiblePasswordBox.Tag is not PasswordBox passwordBox)
        {
            return;
        }

        _syncingPasswordInputs = true;
        passwordBox.Password = visiblePasswordBox.Text;
        _syncingPasswordInputs = false;
    }

    private void PasswordVisibilityButton_OnClick(object sender, RoutedEventArgs e) =>
        TogglePasswordVisibility(
            PasswordBox,
            VisiblePasswordBox,
            PasswordVisibilityButton,
            showButtonText: false);

    private void RegistrationPasswordVisibilityButton_OnClick(object sender, RoutedEventArgs e)
    {
        var showPassword = RegistrationShowPasswordsCheckBox.IsChecked == true;
        var visibility = showPassword ? Visibility.Visible : Visibility.Collapsed;
        VisibleRegistrationPasswordBox.Visibility = visibility;
        RegistrationPasswordBox.Visibility = showPassword ? Visibility.Collapsed : Visibility.Visible;
        VisibleRegistrationConfirmPasswordBox.Visibility = visibility;
        RegistrationConfirmPasswordBox.Visibility =
            showPassword ? Visibility.Collapsed : Visibility.Visible;

        if (showPassword)
        {
            VisibleRegistrationConfirmPasswordBox.Focus();
            VisibleRegistrationConfirmPasswordBox.CaretIndex =
                VisibleRegistrationConfirmPasswordBox.Text.Length;
        }
    }

    private void ResetNewPasswordVisibilityButton_OnClick(object sender, RoutedEventArgs e) =>
        TogglePasswordVisibility(
            ResetNewPasswordBox,
            VisibleResetNewPasswordBox,
            (Button)sender);

    private void ResetConfirmPasswordVisibilityButton_OnClick(object sender, RoutedEventArgs e) =>
        TogglePasswordVisibility(
            ResetConfirmPasswordBox,
            VisibleResetConfirmPasswordBox,
            (Button)sender);

    private static void TogglePasswordVisibility(
        PasswordBox passwordBox,
        TextBox visiblePasswordBox,
        Button toggleButton,
        bool showButtonText = true)
    {
        var showPassword = visiblePasswordBox.Visibility != Visibility.Visible;
        passwordBox.Visibility = showPassword ? Visibility.Collapsed : Visibility.Visible;
        visiblePasswordBox.Visibility = showPassword ? Visibility.Visible : Visibility.Collapsed;
        if (showButtonText)
        {
            toggleButton.Content = showPassword ? "Hide" : "Show";
        }
        toggleButton.ToolTip = showPassword ? "Hide password" : "Show password";
        System.Windows.Automation.AutomationProperties.SetName(
            toggleButton,
            showPassword ? "Hide password" : "Show password");

        if (showPassword)
        {
            visiblePasswordBox.Focus();
            visiblePasswordBox.CaretIndex = visiblePasswordBox.Text.Length;
        }
        else
        {
            passwordBox.Focus();
        }
    }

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
        await AuthenticateWithGoogleAsync(register: false);

    private async void RegistrationGoogleButton_OnClick(object sender, RoutedEventArgs e) =>
        await AuthenticateWithGoogleAsync(register: true);

    private void OpenRegistrationButton_OnClick(object sender, RoutedEventArgs e)
    {
        RegistrationMessage.Text = "";
        RegistrationFirstNameBox.Clear();
        RegistrationLastNameBox.Clear();
        RegistrationEmailBox.Clear();
        RegistrationPasswordBox.Clear();
        RegistrationConfirmPasswordBox.Clear();
        RegistrationShowPasswordsCheckBox.IsChecked = false;
        RegistrationPasswordBox.Visibility = Visibility.Visible;
        VisibleRegistrationPasswordBox.Visibility = Visibility.Collapsed;
        RegistrationConfirmPasswordBox.Visibility = Visibility.Visible;
        VisibleRegistrationConfirmPasswordBox.Visibility = Visibility.Collapsed;
        TransitionAuthenticationLayout(showRegistration: true);
    }

    private async void CreateAccountButton_OnClick(object sender, RoutedEventArgs e)
    {
        RegistrationMessage.Text = "";
        var firstName = RegistrationFirstNameBox.Text.Trim();
        var lastName = RegistrationLastNameBox.Text.Trim();
        var name = $"{firstName} {lastName}".Trim();
        var email = RegistrationEmailBox.Text.Trim().ToLowerInvariant();
        var password = RegistrationPasswordBox.Password;
        if (string.IsNullOrWhiteSpace(firstName)
            || string.IsNullOrWhiteSpace(lastName)
            || string.IsNullOrWhiteSpace(email))
        {
            RegistrationMessage.Text = "Enter your first name, last name, and Gmail address.";
            return;
        }

        if (name.Length > 160)
        {
            RegistrationMessage.Text = "Your first and last name must be 160 characters or fewer.";
            return;
        }

        if (!IsValidRegistrationPassword(password))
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
            if (await _apiClient.RegistrationEmailExistsAsync(email))
            {
                RegistrationMessage.Text =
                    "A StockWise account already exists for this Gmail. Sign in instead.";
                return;
            }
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

    private static bool IsValidRegistrationPassword(string password) =>
        password.Length is >= 8 and <= 128
        && password.Any(character => character is >= 'A' and <= 'Z')
        && password.Any(character =>
            !(character is >= 'A' and <= 'Z')
            && !(character is >= 'a' and <= 'z')
            && !(character is >= '0' and <= '9'));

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

    private void ForgotPasswordButton_OnClick(object sender, RoutedEventArgs e)
    {
        ForgotPasswordEmailBox.Text = EmailBox.Text.Trim();
        ForgotPasswordMessage.Text = "";
        SignInPanel.Visibility = Visibility.Collapsed;
        ForgotPasswordPanel.Visibility = Visibility.Visible;
        ForgotPasswordEmailBox.Focus();
    }

    private async void RequestPasswordResetButton_OnClick(object sender, RoutedEventArgs e)
    {
        ForgotPasswordMessage.Text = "";
        var email = ForgotPasswordEmailBox.Text.Trim();
        if (string.IsNullOrWhiteSpace(email))
        {
            ForgotPasswordMessage.Text = "Enter the email address for your account.";
            return;
        }
        var button = (Button)sender;
        button.IsEnabled = false;
        try
        {
            _apiClient?.Dispose();
            _apiClient = new StockWiseApiClient(ApiServerUrl);
            var response = await _apiClient.RequestPasswordResetAsync(email);
            ForgotPasswordMessage.Foreground = System.Windows.Media.Brushes.LightGreen;
            ForgotPasswordMessage.Text = response.Message
                + " Check your inbox and spam folder. The link expires after 30 minutes. If nothing arrives, the email may not match an active account, or the API's SMTP delivery may have failed; ask the server administrator to check its logs.";
        }
        catch (Exception error) when (error is StockWiseApiException or ArgumentException)
        {
            ForgotPasswordMessage.Foreground = System.Windows.Media.Brushes.Orange;
            ForgotPasswordMessage.Text = error.Message;
        }
        finally
        {
            button.IsEnabled = true;
        }
    }

    private void OpenResetPasswordPanel_OnClick(object sender, RoutedEventArgs e)
    {
        ForgotPasswordPanel.Visibility = Visibility.Collapsed;
        ResetPasswordPanel.Visibility = Visibility.Visible;
        ResetPasswordMessage.Text = "";
        ResetPasswordTokenBox.Focus();
    }

    private async void ResetPasswordButton_OnClick(object sender, RoutedEventArgs e)
    {
        ResetPasswordMessage.Text = "";
        var password = ResetNewPasswordBox.Password;
        if (ResetPasswordTokenBox.Text.Trim().Length < 32)
        {
            ResetPasswordMessage.Text = "Paste the complete reset token from your email link.";
            return;
        }
        if (password.Length < 12 || password.Length > 128
            || !password.Any(character => character is >= 'A' and <= 'Z')
            || !password.Any(character =>
                !(character is >= 'A' and <= 'Z')
                && !(character is >= 'a' and <= 'z')
                && !(character is >= '0' and <= '9')))
        {
            ResetPasswordMessage.Text =
                "Use 12 to 128 characters, including a capital letter and a special character.";
            return;
        }
        if (!string.Equals(password, ResetConfirmPasswordBox.Password, StringComparison.Ordinal))
        {
            ResetPasswordMessage.Text = "The passwords do not match.";
            return;
        }

        var button = (Button)sender;
        button.IsEnabled = false;
        try
        {
            _apiClient?.Dispose();
            _apiClient = new StockWiseApiClient(ApiServerUrl);
            var response = await _apiClient.ResetPasswordAsync(
                ResetPasswordTokenBox.Text.Trim(),
                password);
            ResetPasswordMessage.Text = response.Message;
            ResetNewPasswordBox.Clear();
            ResetConfirmPasswordBox.Clear();
        }
        catch (Exception error) when (error is StockWiseApiException or ArgumentException)
        {
            ResetPasswordMessage.Text = error.Message;
        }
        finally
        {
            button.IsEnabled = true;
        }
    }

    private async Task AuthenticateWithGoogleAsync(bool register)
    {
        if (_authenticationInProgress)
        {
            return;
        }

        var message = register ? RegistrationMessage : LoginMessage;
        message.Text = "";
        _authenticationInProgress = true;
        SignInButton.IsEnabled = false;
        GoogleSignInButton.IsEnabled = false;
        RegistrationGoogleButton.IsEnabled = false;
        CreateAccountButton.IsEnabled = false;
        EmailBox.IsEnabled = false;
        PasswordBox.IsEnabled = false;
        var googleButtonLabel = register
            ? RegistrationGoogleButtonLabel
            : GoogleSignInButtonLabel;
        googleButtonLabel.Text = "Connecting to Google...";
        var googleSignInCancellation = new CancellationTokenSource();
        _googleSignInCancellation = googleSignInCancellation;
        CancelGoogleSignInButton.Visibility = register ? Visibility.Collapsed : Visibility.Visible;
        CancelRegistrationGoogleButton.Visibility = register ? Visibility.Visible : Visibility.Collapsed;

        void RestoreEntryPanel()
        {
            if (register)
            {
                RegistrationPanel.Visibility = Visibility.Visible;
                GooglePasswordSetupPanel.Visibility = Visibility.Collapsed;
            }
            else
            {
                SignInPanel.Visibility = Visibility.Visible;
                TwoFactorPanel.Visibility = Visibility.Collapsed;
                GooglePasswordSetupPanel.Visibility = Visibility.Collapsed;
            }
        }

        try
        {
            _apiClient?.Dispose();
            var apiClient = new StockWiseApiClient(ApiServerUrl);
            _apiClient = apiClient;
            var googleConfig = await apiClient.GetGoogleDesktopClientConfigAsync();

            if (string.IsNullOrWhiteSpace(googleConfig.ClientId))
            {
                message.Text =
                    "Google sign-in isn't configured on the API. Set GOOGLE_DESKTOP_CLIENT_ID in the API server's .env file and restart the API.";
                return;
            }

            if (!googleConfig.TokenExchangeConfigured)
            {
                message.Text =
                    "Google sign-in needs GOOGLE_DESKTOP_CLIENT_SECRET in the API server's .env file. Add the Desktop OAuth client secret and restart the API.";
                return;
            }

            var clientId = googleConfig.ClientId;
            var credential = await new GoogleOAuthClient(clientId, apiClient)
                .AuthenticateAsync(googleSignInCancellation.Token);
            if (register)
            {
                try
                {
                    await apiClient.CheckGoogleRegistrationAsync(
                        credential.IdToken,
                        credential.Nonce);
                }
                catch (StockWiseApiException error) when (
                    error.Message.Contains("already exists", StringComparison.OrdinalIgnoreCase))
                {
                    _pendingGoogleRegistrationEmail = credential.Email;
                    GooglePasswordSetupEmail.Text = credential.Email;
                    GooglePasswordSetupMessage.Text =
                        "A StockWise account already exists for this Gmail. Sign in instead.";
                    GoogleSignInInsteadButton.Visibility = Visibility.Visible;
                    GooglePasswordSetupPanel.Visibility = Visibility.Visible;
                    RegistrationPanel.Visibility = Visibility.Collapsed;
                    return;
                }
                _pendingGoogleRegistrationCredential = credential.IdToken;
                _pendingGoogleRegistrationNonce = credential.Nonce;
                _pendingGoogleRegistrationEmail = credential.Email;
                GooglePasswordSetupEmail.Text = credential.Email;
                GooglePasswordSetupMessage.Text = "";
                GoogleSignInInsteadButton.Visibility = Visibility.Collapsed;
                GooglePasswordBox.Clear();
                GoogleConfirmPasswordBox.Clear();
                GoogleShowPasswordsCheckBox.IsChecked = false;
                GooglePasswordSetupPanel.Visibility = Visibility.Visible;
                RegistrationPanel.Visibility = Visibility.Collapsed;
                GooglePasswordBox.Focus();
                return;
            }

            var result = await apiClient.LoginWithGoogleAsync(
                credential.IdToken,
                credential.Nonce);

            if (result.RegistrationRequired)
            {
                message.Text =
                    "No StockWise account is linked to this Google account. Create an account here first, then try Google sign-in again.";
                return;
            }

            if (result.TwoFactorRequired)
            {
                if (string.IsNullOrWhiteSpace(result.ChallengeToken))
                {
                    message.Text = "The server requested verification but did not return a challenge.";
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
            message.Text = error.Message;
            RestoreEntryPanel();
        }
        catch (Exception error)
        {
            message.Text = $"Google sign-in couldn't be completed. {error.Message}";
            RestoreEntryPanel();
        }
        finally
        {
            _googleSignInCancellation = null;
            googleSignInCancellation.Dispose();
            CancelGoogleSignInButton.Visibility = Visibility.Collapsed;
            CancelRegistrationGoogleButton.Visibility = Visibility.Collapsed;
            _authenticationInProgress = false;
            SignInButton.IsEnabled = true;
            GoogleSignInButton.IsEnabled = true;
            RegistrationGoogleButton.IsEnabled = true;
            CreateAccountButton.IsEnabled = true;
            EmailBox.IsEnabled = true;
            PasswordBox.IsEnabled = true;
            googleButtonLabel.Text = register ? "Sign up with Google" : "Sign in with Google";
        }
    }

    private void CancelGoogleSignInButton_OnClick(object sender, RoutedEventArgs e) =>
        _googleSignInCancellation?.Cancel();

    private async void CreateGoogleAccountButton_OnClick(object sender, RoutedEventArgs e)
    {
        GooglePasswordSetupMessage.Text = "";
        var password = GooglePasswordBox.Password;
        if (!IsValidRegistrationPassword(password))
        {
            GooglePasswordSetupMessage.Text =
                "Use 8 to 128 characters, including a capital letter and a special character.";
            return;
        }
        if (!string.Equals(password, GoogleConfirmPasswordBox.Password, StringComparison.Ordinal))
        {
            GooglePasswordSetupMessage.Text = "The passwords do not match.";
            return;
        }
        if (_apiClient is null
            || string.IsNullOrWhiteSpace(_pendingGoogleRegistrationCredential)
            || string.IsNullOrWhiteSpace(_pendingGoogleRegistrationNonce)
            || string.IsNullOrWhiteSpace(_pendingGoogleRegistrationEmail))
        {
            GooglePasswordSetupMessage.Text = "Your Google sign-up session expired. Start again.";
            return;
        }

        var button = (Button)sender;
        button.IsEnabled = false;
        button.Content = "Creating account...";
        try
        {
            var result = await _apiClient.RegisterWithGoogleAsync(
                _pendingGoogleRegistrationCredential,
                _pendingGoogleRegistrationNonce,
                password);
            var email = _pendingGoogleRegistrationEmail;
            _pendingGoogleRegistrationCredential = null;
            _pendingGoogleRegistrationNonce = null;
            _pendingGoogleRegistrationEmail = null;
            await CompleteSignInAsync(result, email);
        }
        catch (StockWiseApiException error)
        {
            if (error.Message.Contains("already exists", StringComparison.OrdinalIgnoreCase))
            {
                GooglePasswordSetupMessage.Text =
                    "A StockWise account already exists for this Gmail. Sign in instead.";
                GoogleSignInInsteadButton.Visibility = Visibility.Visible;
            }
            else
            {
                GooglePasswordSetupMessage.Text = error.Message;
            }
        }
        finally
        {
            button.IsEnabled = true;
            button.Content = "Create account";
        }
    }

    private void GoogleShowPasswordsCheckBox_OnClick(object sender, RoutedEventArgs e)
    {
        var visible = GoogleShowPasswordsCheckBox.IsChecked == true;
        if (visible)
        {
            VisibleGooglePasswordBox.Text = GooglePasswordBox.Password;
            VisibleGoogleConfirmPasswordBox.Text = GoogleConfirmPasswordBox.Password;
            GooglePasswordBox.Visibility = Visibility.Collapsed;
            GoogleConfirmPasswordBox.Visibility = Visibility.Collapsed;
            VisibleGooglePasswordBox.Visibility = Visibility.Visible;
            VisibleGoogleConfirmPasswordBox.Visibility = Visibility.Visible;
        }
        else
        {
            GooglePasswordBox.Password = VisibleGooglePasswordBox.Text;
            GoogleConfirmPasswordBox.Password = VisibleGoogleConfirmPasswordBox.Text;
            GooglePasswordBox.Visibility = Visibility.Visible;
            GoogleConfirmPasswordBox.Visibility = Visibility.Visible;
            VisibleGooglePasswordBox.Visibility = Visibility.Collapsed;
            VisibleGoogleConfirmPasswordBox.Visibility = Visibility.Collapsed;
        }
    }

    private void CancelGooglePasswordSetupButton_OnClick(object sender, RoutedEventArgs e)
    {
        _pendingGoogleRegistrationCredential = null;
        _pendingGoogleRegistrationNonce = null;
        _pendingGoogleRegistrationEmail = null;
        GooglePasswordBox.Clear();
        GoogleConfirmPasswordBox.Clear();
        GooglePasswordSetupMessage.Text = "";
        GoogleSignInInsteadButton.Visibility = Visibility.Collapsed;
        GooglePasswordSetupPanel.Visibility = Visibility.Collapsed;
        RegistrationPanel.Visibility = Visibility.Visible;
    }

    private void GoogleSignInInsteadButton_OnClick(object sender, RoutedEventArgs e)
    {
        EmailBox.Text = _pendingGoogleRegistrationEmail ?? GooglePasswordSetupEmail.Text;
        _pendingGoogleRegistrationCredential = null;
        _pendingGoogleRegistrationNonce = null;
        _pendingGoogleRegistrationEmail = null;
        GooglePasswordBox.Clear();
        GoogleConfirmPasswordBox.Clear();
        GooglePasswordSetupPanel.Visibility = Visibility.Collapsed;
        GoogleSignInInsteadButton.Visibility = Visibility.Collapsed;
        LoginMessage.Text = "An account with this Gmail already exists. Sign in instead.";
        TransitionAuthenticationLayout(showRegistration: false);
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
        _pendingGoogleRegistrationCredential = null;
        _pendingGoogleRegistrationNonce = null;
        _pendingGoogleRegistrationEmail = null;
        TwoFactorCodeBox.Clear();
        TwoFactorMessage.Text = "";
        if (_registrationLayoutActive)
        {
            TransitionAuthenticationLayout(showRegistration: false);
            return;
        }

        SetAuthenticationPanels(showRegistration: false);
        PasswordBox.Focus();
    }
}
