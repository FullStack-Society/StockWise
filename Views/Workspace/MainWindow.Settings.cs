using System.Collections.ObjectModel;
using System.Globalization;
using System.IO;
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

    private async Task LoadSettingsPageAsync()
    {
        if (_apiClient is null)
        {
            return;
        }
        try
        {
            _accountSettings = await _apiClient.GetAccountSettingsAsync();
            ApplyWorkspaceTheme(_accountSettings.Theme);
            _inventoryDefaults = await _apiClient.GetInventoryDefaultsAsync();
        }
        catch (StockWiseApiException error)
        {
            var root = BeginPage(SettingsPage, "Account Settings", "Manage your profile, security, and preferences.");
            root.Children.Add(new TextBlock { Text = error.Message, TextWrapping = TextWrapping.Wrap });
            return;
        }
        try
        {
            _accountSecurityStatus = await _apiClient.GetAccountSecurityStatusAsync();
        }
        catch (StockWiseApiException error)
        {
            _accountSecurityStatus = null;
            SetWorkspaceStatus(error.Message);
        }
        try
        {
            _securityPrivacyPreferences = await _apiClient.GetSecurityPrivacyPreferencesAsync();
        }
        catch (StockWiseApiException error)
        {
            _securityPrivacyPreferences = null;
            SetWorkspaceStatus(error.Message);
        }
        try
        {
            _usageAnalyticsEnabled = (await _apiClient.GetUsageAnalyticsConsentAsync()).Enabled;
        }
        catch (StockWiseApiException error)
        {
            _usageAnalyticsEnabled = null;
            SetWorkspaceStatus(error.Message);
        }
        BuildSettingsPage();
    }

    private void BuildSettingsPage()
    {
        if (_accountSettings is null)
        {
            return;
        }
        var settings = _accountSettings;
        var root = BeginPage(
            SettingsPage,
            "Account Settings",
            "Update your StockWise profile, preferences, and account security.");
        if (_activeOrganization is null)
        {
            var onboardingContent = new StackPanel();
            var onboardingCard = CreateWorkspaceCard(
                onboardingContent,
                new Thickness(0, 0, 0, 12));
            onboardingContent.Children.Add(new TextBlock
            {
                Text = "Create or join an organization",
                FontSize = 17,
                FontWeight = FontWeights.SemiBold
            });
            onboardingContent.Children.Add(new TextBlock
            {
                Text = "Create an organization from the button below, or accept an invitation from the notification bell. Other workspace pages unlock after you join an organization.",
                TextWrapping = TextWrapping.Wrap,
                Foreground = (System.Windows.Media.Brush)Application.Current.FindResource("MutedBrush"),
                Margin = new Thickness(0, 5, 0, 10)
            });
            AddButton(onboardingContent, "Create organization", CreateWorkspaceOrganizationButton_OnClick);
            root.Children.Add(onboardingCard);
        }
        var settingsLayout = new Grid { MinHeight = 480 };
        settingsLayout.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(230) });
        settingsLayout.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        root.Children.Add(settingsLayout);

        var sidebarContent = new StackPanel();
        var sidebarCard = CreateWorkspaceCard(sidebarContent, new Thickness(0, 0, 8, 0));
        sidebarCard.VerticalAlignment = VerticalAlignment.Top;
        Grid.SetColumn(sidebarCard, 0);
        settingsLayout.Children.Add(sidebarCard);
        var stickyTransform = new System.Windows.Media.TranslateTransform();
        sidebarCard.RenderTransform = stickyTransform;
        var settingsScrollViewer = SettingsPage.Children.OfType<ScrollViewer>().FirstOrDefault();
        void UpdateStickySidebar()
        {
            if (settingsScrollViewer is null || !sidebarCard.IsLoaded || !root.IsLoaded)
            {
                return;
            }

            var sidebarTop = sidebarCard
                .TransformToAncestor(root)
                .Transform(new Point(0, 0))
                .Y - stickyTransform.Y;
            var maximumOffset = Math.Max(
                0,
                settingsLayout.ActualHeight - sidebarCard.ActualHeight);
            stickyTransform.Y = Math.Clamp(
                settingsScrollViewer.VerticalOffset - sidebarTop,
                0,
                maximumOffset);
        }

        if (settingsScrollViewer is not null)
        {
            settingsScrollViewer.ScrollChanged += (_, _) => UpdateStickySidebar();
            settingsScrollViewer.Loaded += (_, _) => UpdateStickySidebar();
        }
        settingsLayout.SizeChanged += (_, _) => UpdateStickySidebar();
        sidebarCard.SizeChanged += (_, _) => UpdateStickySidebar();

        var avatar = new Border
        {
            Width = 64,
            Height = 64,
            CornerRadius = new CornerRadius(32),
            Background = (System.Windows.Media.Brush)Application.Current.FindResource("AccentSoftBrush"),
            BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush"),
            BorderThickness = new Thickness(1),
            HorizontalAlignment = HorizontalAlignment.Center,
            ClipToBounds = true
        };
        void RefreshAvatar()
        {
            avatar.Child = null;
            if (!string.IsNullOrWhiteSpace(settings.AvatarData))
            {
                try
                {
                    var comma = settings.AvatarData!.IndexOf(',');
                    var encoded = comma >= 0 ? settings.AvatarData.Substring(comma + 1) : settings.AvatarData;
                    var bitmap = new BitmapImage();
                    bitmap.BeginInit();
                    bitmap.StreamSource = new MemoryStream(Convert.FromBase64String(encoded));
                    bitmap.CacheOption = BitmapCacheOption.OnLoad;
                    bitmap.EndInit();
                    bitmap.Freeze();
                    avatar.Child = new Image
                    {
                        Source = bitmap,
                        Width = 64,
                        Height = 64,
                        Stretch = System.Windows.Media.Stretch.UniformToFill
                    };
                    return;
                }
                catch (FormatException)
                {
                    // Fall through to the initials avatar.
                }
            }
            avatar.Child = new TextBlock
            {
                Text = string.IsNullOrWhiteSpace(settings.Name) ? "S" : settings.Name.Trim()[..1].ToUpperInvariant(),
                Foreground = (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush"),
                FontSize = 22,
                FontWeight = FontWeights.SemiBold,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            };
        }
        RefreshAvatar();
        sidebarContent.Children.Add(avatar);
        sidebarContent.Children.Add(new TextBlock
        {
            Text = settings.Name,
            FontSize = 14,
            FontWeight = FontWeights.SemiBold,
            TextAlignment = TextAlignment.Center,
            TextTrimming = TextTrimming.CharacterEllipsis,
            Margin = new Thickness(0, 10, 0, 0)
        });
        sidebarContent.Children.Add(new TextBlock
        {
            Text = _activeOrganization?.Role ?? "Workspace member",
            Foreground = (System.Windows.Media.Brush)Application.Current.FindResource("MutedBrush"),
            FontSize = 10,
            TextAlignment = TextAlignment.Center,
            Margin = new Thickness(0, 3, 0, 10)
        });
        var completedChecks = _accountSecurityStatus is null
            ? 0
            : (_accountSecurityStatus.TwoFactorEnabled ? 1 : 0)
                + (_accountSecurityStatus.GoogleAccountConnected ? 1 : 0);
        var healthCompletion = _accountSecurityStatus is null ? 0 : (completedChecks * 100) / 2;
        sidebarContent.Children.Add(new TextBlock
        {
            Text = "ACCOUNT HEALTH",
            FontSize = 9,
            FontWeight = FontWeights.SemiBold,
            Foreground = (System.Windows.Media.Brush)Application.Current.FindResource("MutedBrush"),
            Margin = new Thickness(0, 2, 0, 4)
        });
        sidebarContent.Children.Add(new ProgressBar
        {
            Minimum = 0,
            Maximum = 100,
            Value = healthCompletion,
            Height = 6,
            Margin = new Thickness(0, 0, 0, 4)
        });
        sidebarContent.Children.Add(new TextBlock
        {
            Text = _accountSecurityStatus is null
                ? "Checking authentication and Google account…"
                : $"{completedChecks} of 2 security checks · {healthCompletion}% complete",
            Foreground = (System.Windows.Media.Brush)Application.Current.FindResource("MutedBrush"),
            FontSize = 10,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 0, 0, 8)
        });
        sidebarContent.Children.Add(new Border
        {
            BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush"),
            BorderThickness = new Thickness(0, 1, 0, 0),
            Margin = new Thickness(0, 2, 0, 10)
        });

        var sectionNavigation = new StackPanel();
        sidebarContent.Children.Add(sectionNavigation);
        var settingsContent = new StackPanel { HorizontalAlignment = HorizontalAlignment.Stretch };
        var contentCard = CreateWorkspaceCard(settingsContent, new Thickness(8, 0, 0, 0));
        contentCard.HorizontalAlignment = HorizontalAlignment.Stretch;
        Grid.SetColumn(contentCard, 1);
        settingsLayout.Children.Add(contentCard);
        var settingsSections = new List<(Button Button, FrameworkElement[] Content)>();
        Button? selectedSettingsButton = null;

        void SelectSettingsSection(Button selected, FrameworkElement[] content)
        {
            selectedSettingsButton = selected;
            foreach (var sectionCard in settingsContent.Children.OfType<Border>())
            {
                sectionCard.Child = null;
            }
            settingsContent.Children.Clear();
            foreach (var panel in content)
            {
                panel.HorizontalAlignment = HorizontalAlignment.Stretch;
                var sectionCard = CreateWorkspaceCard(panel, new Thickness(0, 0, 0, 12));
                sectionCard.HorizontalAlignment = HorizontalAlignment.Stretch;
                settingsContent.Children.Add(sectionCard);
            }

            foreach (var section in settingsSections)
            {
                var isSelected = ReferenceEquals(section.Button, selected);
                section.Button.Background = isSelected
                    ? new System.Windows.Media.SolidColorBrush(
                        System.Windows.Media.Color.FromArgb(51, 224, 122, 46))
                    : System.Windows.Media.Brushes.Transparent;
                section.Button.BorderBrush = isSelected
                    ? (System.Windows.Media.Brush)Application.Current.FindResource("AccentBrush")
                    : System.Windows.Media.Brushes.Transparent;
                section.Button.BorderThickness = isSelected
                    ? new Thickness(2, 1, 1, 1)
                    : new Thickness(0);
                section.Button.Foreground = isSelected
                    ? System.Windows.Media.Brushes.White
                    : (System.Windows.Media.Brush)Application.Current.FindResource("MutedBrush");
            }
        }

        void AddSettingsSection(string title, params FrameworkElement[] content)
        {
            var button = new Button
            {
                Content = title,
                HorizontalContentAlignment = HorizontalAlignment.Left,
                MinHeight = 40,
                Padding = new Thickness(10, 0, 8, 0),
                Margin = new Thickness(0, 2, 0, 2),
                Cursor = System.Windows.Input.Cursors.Hand,
                Background = System.Windows.Media.Brushes.Transparent,
                BorderBrush = System.Windows.Media.Brushes.Transparent,
                BorderThickness = new Thickness(0),
                Foreground = (System.Windows.Media.Brush)Application.Current.FindResource("MutedBrush")
            };
            button.Click += (_, _) => SelectSettingsSection(button, content);
            button.MouseEnter += (_, _) =>
            {
                if (ReferenceEquals(button, selectedSettingsButton)) return;
                button.Background = (System.Windows.Media.Brush)Application.Current.FindResource("AccentHoverBrush");
                button.BorderBrush = (System.Windows.Media.Brush)Application.Current.FindResource("BorderBrush");
                button.BorderThickness = new Thickness(1);
                button.Foreground = System.Windows.Media.Brushes.White;
            };
            button.MouseLeave += (_, _) =>
            {
                if (ReferenceEquals(button, selectedSettingsButton)) return;
                button.Background = System.Windows.Media.Brushes.Transparent;
                button.BorderBrush = System.Windows.Media.Brushes.Transparent;
                button.BorderThickness = new Thickness(0);
                button.Foreground = (System.Windows.Media.Brush)Application.Current.FindResource("MutedBrush");
            };
            settingsSections.Add((button, content));
            sectionNavigation.Children.Add(button);
        }

        var profile = new StackPanel
        {
            Margin = new Thickness(0, 0, 0, 18),
            MaxWidth = 720
        };
        profile.Children.Add(new TextBlock { Text = "Personal Profile", FontSize = 19, FontWeight = FontWeights.SemiBold });
        var nameParts = settings.Name.Trim().Split((char[])[' ', '\t', '\r', '\n'], StringSplitOptions.RemoveEmptyEntries);
        var firstName = AddTextField(profile, "FIRST NAME", nameParts.Length > 0 ? nameParts[0] : "");
        var lastName = AddTextField(profile, "LAST NAME", nameParts.Length > 1 ? string.Join(" ", nameParts.Skip(1)) : "");
        var email = AddTextField(profile, "EMAIL ADDRESS", settings.Email);
        email.IsReadOnly = true;
        var roleLabel = _activeOrganization is null
            ? "No organization"
            : $"{CultureInfo.InvariantCulture.TextInfo.ToTitleCase(_activeOrganization.Role)} · {_activeOrganization.OrganizationName}";
        var position = AddTextField(profile, "POSITION", roleLabel);
        position.IsReadOnly = true;
        var ownedOrganizationCount = _organizations.Count(organization =>
            organization.Role.Equals("owner", StringComparison.OrdinalIgnoreCase));
        var organizationsOwned = AddTextField(profile, "ORGANIZATIONS OWNED", ownedOrganizationCount.ToString(CultureInfo.InvariantCulture));
        organizationsOwned.IsReadOnly = true;
        var profileActions = new WrapPanel { Margin = new Thickness(0, 10, 0, 8) };
        profile.Children.Add(profileActions);
        AddButton(profileActions, "Save Changes", async (_, _) =>
        {
            var name = string.Join(" ",
                new[] { firstName.Text.Trim(), lastName.Text.Trim() }.Where(value => value.Length > 0));
            if (name.Length == 0 || name.Length > 160)
            {
                SetWorkspaceStatus("Enter a profile name of 1 to 160 characters.");
                return;
            }
            try
            {
                _accountSettings = await _apiClient!.UpdateAccountProfileAsync(name, settings.Timezone);
                RefreshAvatar();
                SidebarUserName.Text = name;
                TopBarUserName.Text = name;
                TopBarInitials.Text = name[..1].ToUpperInvariant();
                SetWorkspaceStatus("Profile settings saved.");
            }
            catch (StockWiseApiException error)
            {
                SetWorkspaceStatus(error.Message);
            }
        }, true);
        var avatarActions = new WrapPanel { Margin = new Thickness(0, 8, 0, 8) };
        profile.Children.Add(avatarActions);
        AddButton(avatarActions, "Change profile picture", async (_, _) =>
        {
            var dialog = new OpenFileDialog
            {
                Filter = "Profile image|*.png;*.jpg;*.jpeg;*.webp",
                Title = "Choose a profile picture"
            };
            if (dialog.ShowDialog(this) != true)
            {
                return;
            }
            try
            {
                var file = new FileInfo(dialog.FileName);
                if (file.Length > 650_000)
                {
                    SetWorkspaceStatus("Choose a PNG, JPEG, or WebP image smaller than 650 KB.");
                    return;
                }
                var mimeType = file.Extension.ToLowerInvariant() switch
                {
                    ".png" => "image/png",
                    ".jpg" or ".jpeg" => "image/jpeg",
                    ".webp" => "image/webp",
                    _ => throw new InvalidOperationException("Choose a PNG, JPEG, or WebP image.")
                };
                var imageData = $"data:{mimeType};base64,{Convert.ToBase64String(await File.ReadAllBytesAsync(file.FullName))}";
                await _apiClient!.UpdateAccountAvatarAsync(imageData);
                settings.AvatarData = imageData;
                RefreshAvatar();
                SetWorkspaceStatus("Profile picture updated.");
            }
            catch (Exception error) when (error is IOException or StockWiseApiException or InvalidOperationException)
            {
                SetWorkspaceStatus(error.Message);
            }
        });
        var preferencePanel = new StackPanel { MaxWidth = 720 };
        preferencePanel.Children.Add(new TextBlock { Text = "Preferences", FontSize = 19, FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 8, 0, 5) });
        var theme = AddChoice(preferencePanel, "THEME", new[] { "dark", "light", "system" }, settings.Theme);
        preferencePanel.Children.Add(new TextBlock
        {
            Text = "LANGUAGE",
            FontSize = 10,
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 7, 0, 4)
        });
        var language = new ComboBox
        {
            ItemsSource = new[] { "English (US)" },
            SelectedItem = "English (US)",
            IsEnabled = false,
            MinHeight = 32
        };
        preferencePanel.Children.Add(language);
        var timezone = AddChoice(
            preferencePanel,
            "TIME ZONE",
            new[]
            {
                "UTC",
                "Asia/Manila",
                "Asia/Singapore",
                "Asia/Tokyo",
                "Australia/Sydney",
                "Europe/London",
                "Europe/Paris",
                "America/New_York",
                "America/Chicago",
                "America/Denver",
                "America/Los_Angeles"
            },
            settings.Timezone);
        var dateFormat = AddChoice(preferencePanel, "DATE FORMAT", new[] { "mdy", "dmy", "ymd" }, settings.DateFormat);
        var currency = AddChoice(preferencePanel, "CURRENCY", new[] { "USD", "PHP", "EUR" }, settings.Currency);
        var density = AddChoice(preferencePanel, "DISPLAY DENSITY", new[] { "comfortable", "compact" }, settings.Density);
        var inviteNotifications = AddCheckBox(preferencePanel, "Invitation notifications", settings.InvitationNotifications);
        var autoSync = AddCheckBox(preferencePanel, "Auto-sync reports", settings.AutoSyncReports);
        var prioritizeLowStock = AddCheckBox(preferencePanel, "Prioritize low-stock items", settings.PrioritizeLowStock);
        var reorder = AddTextField(
            preferencePanel,
            "DEFAULT REORDER POINT",
            (_inventoryDefaults?.DefaultReorderPoint ?? 50).ToString(CultureInfo.InvariantCulture));
        var preferenceActions = new WrapPanel { Margin = new Thickness(0, 12, 0, 14) };
        preferencePanel.Children.Add(preferenceActions);
        AddButton(preferenceActions, "Save preferences", async (_, _) =>
        {
            if (!int.TryParse(reorder.Text, NumberStyles.None, CultureInfo.InvariantCulture, out var reorderPoint)
                || reorderPoint < 0
                || reorderPoint > int.MaxValue)
            {
                SetWorkspaceStatus("Enter a valid non-negative default reorder point.");
                return;
            }
            try
            {
                _accountSettings = await _apiClient!.UpdateAccountProfileAsync(
                    _accountSettings!.Name,
                    timezone.SelectedItem?.ToString() ?? "UTC");
                _accountSettings = await _apiClient.UpdateAccountPreferencesAsync(new AccountSettingsInfo
                {
                    InvitationNotifications = inviteNotifications.IsChecked == true,
                    Theme = theme.SelectedItem?.ToString() ?? "dark",
                    DateFormat = dateFormat.SelectedItem?.ToString() ?? "mdy",
                    Currency = currency.SelectedItem?.ToString() ?? "USD",
                    Density = density.SelectedItem?.ToString() ?? "comfortable",
                    AutoSyncReports = autoSync.IsChecked == true,
                    PrioritizeLowStock = prioritizeLowStock.IsChecked == true
                });
                ApplyWorkspaceTheme(_accountSettings.Theme);
                _inventoryDefaults = await _apiClient.UpdateInventoryDefaultsAsync(reorderPoint);
                SidebarUserName.Text = _accountSettings.Name;
                TopBarUserName.Text = _accountSettings.Name;
                TopBarInitials.Text = string.IsNullOrWhiteSpace(_accountSettings.Name)
                    ? "S"
                    : _accountSettings.Name.Trim()[..1].ToUpperInvariant();
                SetWorkspaceStatus("Profile and preferences saved.");
                BuildSettingsPage();
            }
            catch (StockWiseApiException error)
            {
                SetWorkspaceStatus(error.Message);
            }
        }, true);

        var securityPanel = new StackPanel { MaxWidth = 720, Margin = new Thickness(0, 12, 0, 18) };
        securityPanel.Children.Add(new TextBlock { Text = "Security", FontSize = 19, FontWeight = FontWeights.SemiBold });
        var currentPassword = new PasswordBox { Margin = new Thickness(0, 6, 0, 0), MinHeight = 34, Padding = new Thickness(8, 5, 8, 5) };
        securityPanel.Children.Add(new TextBlock { Text = "CURRENT PASSWORD", FontSize = 10, FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 8, 0, 4) });
        securityPanel.Children.Add(currentPassword);
        var newPassword = new PasswordBox { Margin = new Thickness(0, 6, 0, 0), MinHeight = 34, Padding = new Thickness(8, 5, 8, 5) };
        securityPanel.Children.Add(new TextBlock { Text = "NEW PASSWORD", FontSize = 10, FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 8, 0, 4) });
        securityPanel.Children.Add(newPassword);
        var securityActions = new WrapPanel { Margin = new Thickness(0, 10, 0, 0) };
        securityPanel.Children.Add(securityActions);
        AddButton(securityActions, "Change password", async (_, _) =>
        {
            if (currentPassword.Password.Length == 0 || newPassword.Password.Length < 8)
            {
                SetWorkspaceStatus("Enter your current password and a new password of at least 8 characters.");
                return;
            }
            try
            {
                await _apiClient!.UpdatePasswordAsync(currentPassword.Password, newPassword.Password);
                currentPassword.Clear();
                newPassword.Clear();
                SetWorkspaceStatus("Password changed.");
            }
            catch (StockWiseApiException error)
            {
                SetWorkspaceStatus(error.Message);
            }
        });
        AddButton(securityActions, "Two-factor authentication", async (_, _) => await ToggleTwoFactorAsync());
        var privacyPanel = new StackPanel { MaxWidth = 720, Margin = new Thickness(0, 12, 0, 18) };
        privacyPanel.Children.Add(new TextBlock
        {
            Text = "Privacy",
            FontSize = 19,
            FontWeight = FontWeights.SemiBold
        });
        var loginAlerts = AddCheckBox(
            privacyPanel,
            "Email me when a new device or browser signs in",
            _securityPrivacyPreferences?.LoginAlertEmails ?? false);
        var idleSignOut = AddCheckBox(
            privacyPanel,
            "Sign out after 30 minutes without activity",
            _securityPrivacyPreferences?.AutoSignOutIdle ?? false);
        var analyticsConsent = AddCheckBox(
            privacyPanel,
            "Store anonymous daily page-view analytics",
            _usageAnalyticsEnabled ?? false);
        loginAlerts.IsEnabled = _securityPrivacyPreferences is not null;
        idleSignOut.IsEnabled = _securityPrivacyPreferences is not null;
        analyticsConsent.IsEnabled = _usageAnalyticsEnabled.HasValue;
        privacyPanel.Children.Add(new TextBlock
        {
            Text = "Analytics stores daily page-view totals only; it does not store account identities, products, or inventory details.",
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 4, 0, 8),
            Foreground = System.Windows.Media.Brushes.LightGray
        });
        var privacyActions = new WrapPanel();
        privacyPanel.Children.Add(privacyActions);
        AddButton(privacyActions, "Save privacy settings", async (_, _) =>
        {
            if (_securityPrivacyPreferences is null || !_usageAnalyticsEnabled.HasValue)
            {
                SetWorkspaceStatus("Privacy settings could not be loaded. Refresh and try again.");
                return;
            }
            try
            {
                _securityPrivacyPreferences = await _apiClient!.UpdateSecurityPrivacyPreferencesAsync(
                    new SecurityPrivacyPreferencesInfo
                    {
                        LoginAlertEmails = loginAlerts.IsChecked == true,
                        AutoSignOutIdle = idleSignOut.IsChecked == true
                    });
                _usageAnalyticsEnabled = (await _apiClient.UpdateUsageAnalyticsConsentAsync(
                    analyticsConsent.IsChecked == true)).Enabled;
                SetWorkspaceStatus("Privacy settings saved.");
            }
            catch (StockWiseApiException error)
            {
                SetWorkspaceStatus(error.Message);
            }
        }, true);
        var dangerZonePanel = new StackPanel { MaxWidth = 720, Margin = new Thickness(0, 12, 0, 18) };
        dangerZonePanel.Children.Add(new TextBlock
        {
            Text = "Danger zone",
            FontSize = 18,
            FontWeight = FontWeights.SemiBold
        });
        dangerZonePanel.Children.Add(new TextBlock
        {
            Text = "Permanently deactivate your account. First transfer ownership of or delete every organization you own. Historical records are retained.",
            Foreground = (System.Windows.Media.Brush)Application.Current.FindResource("MutedBrush"),
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 4, 0, 8)
        });
        var accountActions = new WrapPanel { Margin = new Thickness(0, 6, 0, 0) };
        dangerZonePanel.Children.Add(accountActions);
        AddButton(accountActions, "Delete my account", async (_, _) =>
        {
            var ownedOrganizations = _organizations
                .Where(organization => organization.Role.Equals(
                    "owner", StringComparison.OrdinalIgnoreCase))
                .Select(organization => organization.OrganizationName)
                .ToArray();
            if (ownedOrganizations.Length > 0)
            {
                MessageBox.Show(
                    this,
                    "Before deleting your account, transfer ownership of or delete every organization you own:\n\n"
                        + string.Join("\n", ownedOrganizations),
                    "Organization ownership required",
                    MessageBoxButton.OK,
                    MessageBoxImage.Information);
                return;
            }
            if (MessageBox.Show(
                this,
                "Permanently deactivate your StockWise account? This cannot be undone.",
                "Delete account",
                MessageBoxButton.YesNo,
                MessageBoxImage.Warning) != MessageBoxResult.Yes)
            {
                return;
            }
            try
            {
                await _apiClient!.DeleteAccountAsync();
                SignOutButton_OnClick(this, new RoutedEventArgs());
            }
            catch (StockWiseApiException error)
            {
                SetWorkspaceStatus(error.Message);
            }
        });
        var billingInfo = new StackPanel { MaxWidth = 720 };
        billingInfo.Children.Add(new TextBlock
        {
            Text = "Billing & Subscription",
            FontSize = 19,
            FontWeight = FontWeights.SemiBold
        });
        billingInfo.Children.Add(new TextBlock
        {
            Text = "Current plan",
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 14, 0, 4)
        });
        billingInfo.Children.Add(new TextBlock
        {
            Text = "Not configured · Billing is not connected",
            Foreground = System.Windows.Media.Brushes.LightGray,
            TextWrapping = TextWrapping.Wrap
        });
        billingInfo.Children.Add(new TextBlock
        {
            Text = "Available plans",
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 14, 0, 4)
        });
        billingInfo.Children.Add(new TextBlock
        {
            Text = "Plan previews are informational. No plan can be selected or purchased yet.",
            Foreground = System.Windows.Media.Brushes.LightGray,
            TextWrapping = TextWrapping.Wrap
        });
        billingInfo.Children.Add(new TextBlock
        {
            Text = "Payment method",
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 14, 0, 4)
        });
        billingInfo.Children.Add(new TextBlock
        {
            Text = "No payment methods on file.",
            Foreground = System.Windows.Media.Brushes.LightGray
        });

        StackPanel? organizationPanel = null;
        if (_activeOrganization?.Role.Equals("owner", StringComparison.OrdinalIgnoreCase) == true)
        {
            organizationPanel = new StackPanel { MaxWidth = 720, Margin = new Thickness(0, 20, 0, 18) };
            organizationPanel.Children.Add(new TextBlock
            {
                Text = "Organization",
                FontSize = 19,
                FontWeight = FontWeights.SemiBold
            });
            var organizationName = AddTextField(
                organizationPanel, "ORGANIZATION NAME", _activeOrganization.OrganizationName);
            var organizationActions = new WrapPanel { Margin = new Thickness(0, 10, 0, 8) };
            organizationPanel.Children.Add(organizationActions);
            AddButton(organizationActions, "Save organization name", async (_, _) =>
            {
                if (string.IsNullOrWhiteSpace(organizationName.Text)
                    || organizationName.Text.Trim().Length > 160)
                {
                    SetWorkspaceStatus("Enter an organization name of 1 to 160 characters.");
                    return;
                }
                try
                {
                    await _apiClient!.RenameOrganizationAsync(
                        RequireOrganization().OrganizationId,
                        organizationName.Text.Trim());
                    await LoadOrganizationsAsync(_account!.Email);
                }
                catch (StockWiseApiException error)
                {
                    SetWorkspaceStatus(error.Message);
                }
            });
            AddButton(organizationActions, "Transfer ownership", async (_, _) =>
            {
                var target = PromptText("Transfer ownership", "New owner's email address:");
                if (string.IsNullOrWhiteSpace(target))
                {
                    return;
                }
                if (MessageBox.Show(
                    this,
                    $"Transfer ownership of {_activeOrganization.OrganizationName} to {target.Trim()}? Your role will become Manager.",
                    "Confirm ownership transfer",
                    MessageBoxButton.YesNo,
                    MessageBoxImage.Warning) != MessageBoxResult.Yes)
                {
                    return;
                }
                try
                {
                    await _apiClient!.TransferOrganizationOwnershipAsync(
                        RequireOrganization().OrganizationId, target.Trim());
                    await LoadOrganizationsAsync(_account!.Email);
                }
                catch (StockWiseApiException error)
                {
                    SetWorkspaceStatus(error.Message);
                }
            });
            AddButton(organizationActions, "Delete organization", async (_, _) =>
            {
                var organization = RequireOrganization();
                try
                {
                    var members = await _apiClient!.GetOrganizationMembersAsync(
                        organization.OrganizationId);
                    var otherActiveMembers = members
                        .Where(member =>
                            member.Status.Equals("Active", StringComparison.OrdinalIgnoreCase)
                            && !member.Email.Equals(
                                _account!.Email,
                                StringComparison.OrdinalIgnoreCase))
                        .Select(member => member.Email)
                        .ToArray();
                    if (otherActiveMembers.Length > 0)
                    {
                        MessageBox.Show(
                            this,
                            "Remove all other active members before deleting this organization. You must be the only active member.\n\n"
                                + string.Join("\n", otherActiveMembers),
                            "Organization still has members",
                            MessageBoxButton.OK,
                            MessageBoxImage.Information);
                        return;
                    }
                }
                catch (StockWiseApiException error)
                {
                    SetWorkspaceStatus(error.Message);
                    return;
                }
                if (MessageBox.Show(
                    this,
                    $"Permanently delete {organization.OrganizationName} and its inventory, history, invitations, and orders? You must be its only active member.",
                    "Delete organization",
                    MessageBoxButton.YesNo,
                    MessageBoxImage.Warning) != MessageBoxResult.Yes)
                {
                    return;
                }
                try
                {
                    await _apiClient!.DeleteOrganizationAsync(organization.OrganizationId);
                    await LoadOrganizationsAsync(_account!.Email);
                }
                catch (StockWiseApiException error)
                {
                    SetWorkspaceStatus(error.Message);
                }
            });
        }

        AddSettingsSection("Personal Profile", profile, dangerZonePanel);
        AddSettingsSection(
            "Security & Privacy",
            organizationPanel is null
                ? new FrameworkElement[] { securityPanel, privacyPanel }
                : new FrameworkElement[] { securityPanel, privacyPanel, organizationPanel });
        AddSettingsSection("Preferences", preferencePanel);
        if (_activeOrganization?.Role.Equals("owner", StringComparison.OrdinalIgnoreCase) == true)
        {
            AddSettingsSection("Billing & Subscription", billingInfo);
        }
        SelectSettingsSection(
            settingsSections[0].Button,
            settingsSections[0].Content);
    }

    private static ComboBox AddChoice(Panel panel, string label, IEnumerable<string> values, string selected)
    {
        panel.Children.Add(new TextBlock
        {
            Text = label,
            FontSize = 10,
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 7, 0, 4)
        });
        var combo = new ComboBox
        {
            ItemsSource = values.ToList(),
            SelectedItem = selected,
            MinHeight = 32
        };
        panel.Children.Add(combo);
        return combo;
    }

    private static CheckBox AddCheckBox(Panel panel, string label, bool isChecked)
    {
        var checkBox = new CheckBox
        {
            Content = label,
            IsChecked = isChecked,
            Margin = new Thickness(0, 8, 0, 2)
        };
        panel.Children.Add(checkBox);
        return checkBox;
    }

    private async Task ToggleTwoFactorAsync()
    {
        if (_apiClient is null)
        {
            return;
        }
        try
        {
            var status = await _apiClient.GetTwoFactorStatusAsync();
            if (status.Enabled)
            {
                var code = PromptText("Disable two-factor authentication", "Enter your authenticator code or recovery code:");
                if (string.IsNullOrWhiteSpace(code))
                {
                    return;
                }
                await _apiClient.DisableTwoFactorAsync(code.Trim());
                SetWorkspaceStatus("Two-factor authentication disabled.");
                return;
            }

            var enrollment = await _apiClient.BeginTwoFactorEnrollmentAsync();
            MessageBox.Show(
                this,
                $"Add this account to your authenticator app, then enter its current code.\n\nSecret: {enrollment.Secret}\n\nProvisioning URI: {enrollment.OtpauthUri}",
                "Set up two-factor authentication",
                MessageBoxButton.OK,
                MessageBoxImage.Information);
            var verificationCode = PromptText("Verify authenticator", "Enter the 6-digit authenticator code:");
            if (string.IsNullOrWhiteSpace(verificationCode))
            {
                return;
            }
            var recovery = await _apiClient.ConfirmTwoFactorEnrollmentAsync(verificationCode.Trim());
            MessageBox.Show(
                this,
                "Save these recovery codes somewhere safe. Each can be used once:\n\n" + string.Join(Environment.NewLine, recovery.RecoveryCodes),
                "Two-factor authentication enabled",
                MessageBoxButton.OK,
                MessageBoxImage.Warning);
            SetWorkspaceStatus("Two-factor authentication enabled.");
        }
        catch (StockWiseApiException error)
        {
            SetWorkspaceStatus(error.Message);
        }
    }
}
