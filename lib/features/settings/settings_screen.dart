import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart'
    show MissingPluginException, PlatformException;

import '../../core/network/api_client.dart';
import '../../core/network/apis/settings_api.dart';
import '../../core/network/session_store.dart';
import '../../core/preferences/app_preferences.dart';
import '../../core/theme/app_theme.dart';
import '../notifications/stock_alert_service.dart';
import 'settings_page.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.token,
    required this.onAccountDeleted,
    this.initialSection,
    this.onManageOrganization,
  });
  final String token;
  final VoidCallback onAccountDeleted;
  final VoidCallback? onManageOrganization;
  final String? initialSection;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _api = SettingsApi(ApiClient());
  final _name = TextEditingController();
  final _reorderPoint = TextEditingController();
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  late Future<List<Map<String, dynamic>>> _settings;
  String _timezone = 'Asia/Manila';
  bool _initialized = false;
  bool _saving = false;
  bool _uploadingAvatar = false;
  String? _avatarData;
  bool _invitationNotifications = true,
      _autoSync = false,
      _prioritizeLowStock = true;
  bool _loginAlerts = true,
      _autoSignOut = false,
      _analyticsConsent = false,
      _mfaEnabled = false,
      _stockAlertsEnabled = false;
  String _theme = 'dark',
      _dateFormat = 'mdy',
      _currency = 'PHP',
      _density = 'comfortable';
  @override
  void initState() {
    super.initState();
    _settings = Future.wait([
      _api.settings(widget.token),
      _api.inventoryDefaults(widget.token),
    ]);
    _settings.then((values) {
      if (!mounted || _initialized) return;
      final profile = values[0];
      _name.text = profile['name']?.toString() ?? '';
      _avatarData = profile['avatar_data']?.toString();
      _timezone = profile['timezone']?.toString() ?? 'Asia/Manila';
      _reorderPoint.text =
          values[1]['default_reorder_point']?.toString() ?? '50';
      _invitationNotifications = profile['invitation_notifications'] != false;
      _autoSync = profile['auto_sync_reports'] == true;
      _prioritizeLowStock = profile['prioritize_low_stock'] != false;
      _theme = profile['theme']?.toString() ?? 'dark';
      _dateFormat = profile['date_format']?.toString() ?? 'mdy';
      _currency = profile['currency']?.toString() ?? 'PHP';
      _density = profile['density']?.toString() ?? 'comfortable';
      AppPreferencesScope.maybeOf(context, listen: false)?.update(
        theme: _theme,
        dateFormat: _dateFormat,
        currency: _currency,
        density: _density,
        autoSyncReports: _autoSync,
        invitationNotifications: _invitationNotifications,
        prioritizeLowStock: _prioritizeLowStock,
      );
      setState(() => _initialized = true);
    });
    _loadSecurity();
    _loadStockAlertPreference();
  }

  Future<void> _loadStockAlertPreference() async {
    try {
      final enabled = await const SessionStore().readStockAlertsEnabled();
      if (!mounted) return;
      setState(() => _stockAlertsEnabled = enabled);
      AppPreferencesScope.maybeOf(
        context,
        listen: false,
      )?.update(stockAlertsEnabled: enabled);
    } on PlatformException catch (error) {
      if (mounted) {
        _message(
          'Could not read stock alert preference: ${error.message}',
          error: true,
        );
      }
    } on MissingPluginException catch (error) {
      if (mounted) {
        _message(
          'Stock alert preferences are not available: $error',
          error: true,
        );
      }
    }
  }

  Future<void> _setStockAlertsEnabled(bool enabled) async {
    try {
      if (enabled && !await StockAlertService.instance.requestPermission()) {
        _message(
          'Allow StockWise notifications in your device settings to enable stock alerts.',
          error: true,
        );
        return;
      }
      await const SessionStore().saveStockAlertsEnabled(enabled);
      if (!mounted) return;
      setState(() => _stockAlertsEnabled = enabled);
      AppPreferencesScope.maybeOf(
        context,
        listen: false,
      )?.update(stockAlertsEnabled: enabled);
    } on PlatformException catch (error) {
      _message('Could not update notification permission: ${error.message}', error: true);
    } on MissingPluginException catch (error) {
      _message('Stock alerts are not available on this device: $error', error: true);
    }
  }

  Future<void> _loadSecurity() async {
    try {
      final mfa = await _api.twoFactorStatus(widget.token);
      final privacy = await _api.securityPreferences(widget.token);
      final analytics = await _api.usageAnalyticsConsent(widget.token);
      if (!mounted) return;
      setState(() {
        _mfaEnabled = mfa['enabled'] == true;
        _loginAlerts = privacy['login_alert_emails'] != false;
        _autoSignOut = privacy['auto_sign_out_idle'] == true;
        _analyticsConsent = analytics;
      });
      AppPreferencesScope.maybeOf(
        context,
        listen: false,
      )?.update(analyticsConsent: _analyticsConsent);
      AppPreferencesScope.maybeOf(
        context,
        listen: false,
      )?.update(autoSignOutIdle: _autoSignOut);
    } on ApiException catch (error) {
      if (mounted) _message(error.message, error: true);
    }
  }

  void _message(String text, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: error ? AppColors.danger : AppColors.success,
        ),
      );

  @override
  void dispose() {
    _name.dispose();
    _reorderPoint.dispose();
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _changePassword() async {
    if (_newPassword.text.length < 12 ||
        _newPassword.text != _confirmPassword.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Use a matching new password with at least 12 characters.',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _api.updatePassword(
        widget.token,
        _currentPassword.text,
        _newPassword.text,
      );
      _currentPassword.clear();
      _newPassword.clear();
      _confirmPassword.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password changed.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save() async {
    final parsed = int.tryParse(_reorderPoint.text);
    if (_name.text.trim().isEmpty || parsed == null || parsed < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a name and a non-negative reorder point.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await Future.wait([
        _api.updateProfile(widget.token, _name.text, _timezone),
        _api.updateInventoryDefaults(widget.token, parsed),
        _api.updatePreferences(widget.token, {
          'invitation_notifications': _invitationNotifications,
          'theme': _theme,
          'date_format': _dateFormat,
          'currency': _currency,
          'density': _density,
          'auto_sync_reports': _autoSync,
          'prioritize_low_stock': _prioritizeLowStock,
        }),
        _api.updateSecurityPreferences(widget.token, {
          'login_alert_emails': _loginAlerts,
          'auto_sign_out_idle': _autoSignOut,
        }),
        _api.updateUsageAnalyticsConsent(widget.token, _analyticsConsent),
      ]);
      if (!mounted) return;
      AppPreferencesScope.maybeOf(context, listen: false)?.update(
        theme: _theme,
        dateFormat: _dateFormat,
        currency: _currency,
        density: _density,
        autoSyncReports: _autoSync,
        autoSignOutIdle: _autoSignOut,
        invitationNotifications: _invitationNotifications,
        prioritizeLowStock: _prioritizeLowStock,
        analyticsConsent: _analyticsConsent,
        stockAlertsEnabled: _stockAlertsEnabled,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Settings saved.'),
          backgroundColor: AppColors.success,
        ),
      );
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _chooseAvatar() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
        withData: true,
      );
      if (result == null) return;
      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null) {
        _message('Could not read the selected image.', error: true);
        return;
      }
      if (bytes.length > 650000) {
        _message(
          'Choose a JPEG, PNG, or WebP image smaller than 650 KB.',
          error: true,
        );
        return;
      }
      final extension = file.extension?.toLowerCase();
      final mimeType = switch (extension) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => null,
      };
      if (mimeType == null) {
        _message('Choose a JPEG, PNG, or WebP image.', error: true);
        return;
      }
      final data = 'data:$mimeType;base64,${base64Encode(bytes)}';
      setState(() => _uploadingAvatar = true);
      final saved = await _api.updateAvatar(widget.token, data);
      if (!mounted) return;
      setState(() => _avatarData = saved['avatar_data']?.toString() ?? data);
      _message('Profile image updated.');
    } on ApiException catch (error) {
      if (mounted) _message(error.message, error: true);
    } on PlatformException catch (error) {
      if (mounted) {
        _message('Could not select the image: ${error.message}', error: true);
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _removeAvatar() async {
    setState(() => _uploadingAvatar = true);
    try {
      await _api.updateAvatar(widget.token, null);
      if (!mounted) return;
      setState(() => _avatarData = null);
      _message('Profile image removed.');
    } on ApiException catch (error) {
      if (mounted) _message(error.message, error: true);
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _startMfa() async {
    try {
      final info = await _api.beginTwoFactor(widget.token);
      if (!mounted) return;
      final code = TextEditingController();
      final secret = info['secret']?.toString() ?? '';
      final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Set up authenticator'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add this key to your authenticator app, then enter its 6-digit code.',
              ),
              const SizedBox(height: 12),
              SelectableText('Secret: $secret'),
              const SizedBox(height: 10),
              TextField(
                controller: code,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Verification code',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, code.text.trim()),
              child: const Text('Verify'),
            ),
          ],
        ),
      );
      code.dispose();
      if (result == null || result.isEmpty) return;
      final confirmed = await _api.confirmTwoFactor(widget.token, result);
      if (!mounted) return;
      final recovery = (confirmed['recovery_codes'] as List? ?? const []).join(
        '\n',
      );
      setState(() => _mfaEnabled = true);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Save your recovery codes'),
          content: SelectableText(
            recovery.isEmpty ? 'Two-factor authentication enabled.' : recovery,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } on ApiException catch (error) {
      if (mounted) _message(error.message, error: true);
    }
  }

  Future<void> _disableMfa() async {
    final code = TextEditingController();
    final entered = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Disable two-factor authentication'),
        content: TextField(
          controller: code,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Authenticator or recovery code',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, code.text.trim()),
            child: const Text('Disable'),
          ),
        ],
      ),
    );
    code.dispose();
    if (entered == null || entered.isEmpty) return;
    try {
      await _api.disableTwoFactor(widget.token, entered);
      if (mounted) setState(() => _mfaEnabled = false);
    } on ApiException catch (error) {
      if (mounted) _message(error.message, error: true);
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your StockWise account?'),
        content: const Text(
          'This deactivates your account and removes your access. Transfer ownership or delete any organizations you own first. This action cannot be undone from the mobile app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _api.deleteAccount(widget.token);
      if (mounted) widget.onAccountDeleted();
    } on ApiException catch (error) {
      if (mounted) _message(error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) => SettingsPage(
    initialSection: widget.initialSection,
    onManageOrganization: widget.onManageOrganization,
    settings: _settings,
    nameController: _name,
    reorderPointController: _reorderPoint,
    currentPasswordController: _currentPassword,
    newPasswordController: _newPassword,
    confirmPasswordController: _confirmPassword,
    timezone: _timezone,
    theme: _theme,
    currency: _currency,
    dateFormat: _dateFormat,
    density: _density,
    invitationNotifications: _invitationNotifications,
    stockAlertsEnabled: _stockAlertsEnabled,
    avatarData: _avatarData,
    uploadingAvatar: _uploadingAvatar,
    prioritizeLowStock: _prioritizeLowStock,
    autoSync: _autoSync,
    loginAlerts: _loginAlerts,
    autoSignOut: _autoSignOut,
    analyticsConsent: _analyticsConsent,
    mfaEnabled: _mfaEnabled,
    saving: _saving,
    onRetry: () => setState(() {
      _initialized = false;
      _settings = Future.wait([
        _api.settings(widget.token),
        _api.inventoryDefaults(widget.token),
      ]);
    }),
    onTimezoneChanged: (v) => setState(() => _timezone = v),
    onThemeChanged: (v) => setState(() => _theme = v),
    onCurrencyChanged: (v) => setState(() => _currency = v),
    onDateFormatChanged: (v) => setState(() => _dateFormat = v),
    onDensityChanged: (v) => setState(() => _density = v),
    onInvitationNotificationsChanged: (v) =>
        setState(() => _invitationNotifications = v),
    onPrioritizeLowStockChanged: (v) => setState(() => _prioritizeLowStock = v),
    onAutoSyncChanged: (v) => setState(() => _autoSync = v),
    onLoginAlertsChanged: (v) => setState(() => _loginAlerts = v),
    onAutoSignOutChanged: (v) => setState(() => _autoSignOut = v),
    onAnalyticsConsentChanged: (v) => setState(() => _analyticsConsent = v),
    onStockAlertsChanged: _setStockAlertsEnabled,
    onSave: _save,
    onChooseAvatar: _chooseAvatar,
    onRemoveAvatar: _removeAvatar,
    onChangePassword: _changePassword,
    onStartMfa: _startMfa,
    onDisableMfa: _disableMfa,
    onDeleteAccount: _deleteAccount,
  );
}
