import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';

/// Settings page presentation. [SettingsScreen] supplies preferences and actions.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    this.initialSection,
    this.onManageOrganization,
    required this.settings,
    required this.avatarData,
    required this.uploadingAvatar,
    required this.nameController,
    required this.reorderPointController,
    required this.currentPasswordController,
    required this.newPasswordController,
    required this.confirmPasswordController,
    required this.timezone,
    required this.theme,
    required this.currency,
    required this.dateFormat,
    required this.density,
    required this.invitationNotifications,
    required this.stockAlertsEnabled,
    required this.prioritizeLowStock,
    required this.autoSync,
    required this.loginAlerts,
    required this.autoSignOut,
    required this.analyticsConsent,
    required this.mfaEnabled,
    required this.saving,
    required this.onRetry,
    required this.onTimezoneChanged,
    required this.onThemeChanged,
    required this.onCurrencyChanged,
    required this.onDateFormatChanged,
    required this.onDensityChanged,
    required this.onInvitationNotificationsChanged,
    required this.onStockAlertsChanged,
    required this.onPrioritizeLowStockChanged,
    required this.onAutoSyncChanged,
    required this.onLoginAlertsChanged,
    required this.onAutoSignOutChanged,
    required this.onAnalyticsConsentChanged,
    required this.onSave,
    required this.onChooseAvatar,
    required this.onRemoveAvatar,
    required this.onChangePassword,
    required this.onStartMfa,
    required this.onDisableMfa,
    required this.onDeleteAccount,
  });

  final String? initialSection;
  final VoidCallback? onManageOrganization;
  final Future<List<Map<String, dynamic>>> settings;
  final String? avatarData;
  final bool uploadingAvatar;
  final TextEditingController nameController, reorderPointController;
  final TextEditingController currentPasswordController,
      newPasswordController,
      confirmPasswordController;
  final String timezone, theme, currency, dateFormat, density;
  final bool invitationNotifications, stockAlertsEnabled;
  final bool prioritizeLowStock, autoSync;
  final bool loginAlerts, autoSignOut, analyticsConsent, mfaEnabled, saving;
  final VoidCallback onRetry,
      onSave,
      onChangePassword,
      onStartMfa,
      onDisableMfa,
      onDeleteAccount;
  final VoidCallback onChooseAvatar, onRemoveAvatar;
  final ValueChanged<String> onTimezoneChanged,
      onThemeChanged,
      onCurrencyChanged,
      onDateFormatChanged,
      onDensityChanged;
  final ValueChanged<bool> onInvitationNotificationsChanged,
      onStockAlertsChanged,
      onPrioritizeLowStockChanged,
      onAutoSyncChanged;
  final ValueChanged<bool> onLoginAlertsChanged,
      onAutoSignOutChanged,
      onAnalyticsConsentChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _scrollController = ScrollController();
  final _profileKey = GlobalKey();
  final _securityKey = GlobalKey();
  final _preferencesKey = GlobalKey();
  final _billingKey = GlobalKey();
  String _selectedSection = 'Profile';
  bool _initialSectionApplied = false;
  GlobalKey? _pendingSectionKey;
  bool _sectionScrollScheduled = false;

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSection != widget.initialSection) {
      _initialSectionApplied = false;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _goToSection(String label, GlobalKey key) {
    setState(() {
      _selectedSection = label;
      _pendingSectionKey = key;
    });
    _scheduleSectionScroll();
  }

  void _scheduleSectionScroll() {
    if (_pendingSectionKey == null || _sectionScrollScheduled) return;
    _sectionScrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sectionScrollScheduled = false;
      if (!mounted) return;
      final target = _pendingSectionKey?.currentContext;
      if (target == null) return;
      _pendingSectionKey = null;
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
        alignment: .04,
      );
    });
  }

  Widget _settingsTab(String label, IconData icon, GlobalKey key) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: Semantics(
      button: true,
      selected: _selectedSection == label,
      label: label,
      child: GestureDetector(
        onTap: () => _goToSection(label, key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: _selectedSection == label
                ? AppColors.accent
                : Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _selectedSection == label
                  ? AppColors.accent
                  : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: _selectedSection == label
                    ? Colors.white
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: _selectedSection == label
                      ? Colors.white
                      : Theme.of(context).colorScheme.onSurface,
                  fontSize: 13,
                  fontWeight: _selectedSection == label
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: widget.settings,
    builder: (context, snapshot) {
      if (snapshot.hasData) _scheduleSectionScroll();
      if (snapshot.hasData &&
          !_initialSectionApplied &&
          widget.initialSection != null) {
        _initialSectionApplied = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          switch (widget.initialSection) {
            case 'Security & Privacy':
              _goToSection('Security & Privacy', _securityKey);
              break;
            case 'Preferences':
              _goToSection('Preferences', _preferencesKey);
              break;
            case 'Billing':
              _goToSection('Billing', _billingKey);
              break;
            default:
              _goToSection('Profile', _profileKey);
          }
        });
      }
      return SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Account Settings',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            const Text(
              'Manage your profile information, account security, and preferences.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _settingsTab('Profile', Icons.person_outline, _profileKey),
                  _settingsTab(
                    'Security & Privacy',
                    Icons.shield_outlined,
                    _securityKey,
                  ),
                  _settingsTab('Preferences', Icons.tune, _preferencesKey),
                  _settingsTab(
                    'Billing',
                    Icons.credit_card_outlined,
                    _billingKey,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              SectionCard(
                child: Column(
                  children: [
                    Text(
                      snapshot.error.toString(),
                      style: const TextStyle(color: AppColors.danger),
                    ),
                    TextButton(
                      onPressed: widget.onRetry,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            if (!snapshot.hasData && !snapshot.hasError)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (snapshot.hasData) ...[
              SectionCard(
                key: _profileKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeading('Account profile'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: AppColors.accentSoft,
                          backgroundImage: widget.avatarData == null
                              ? null
                              : MemoryImage(
                                  base64Decode(
                                    widget.avatarData!.split(',').last,
                                  ),
                                ),
                          child: widget.avatarData == null
                              ? const Icon(
                                  Icons.person_outline,
                                  color: AppColors.accent,
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Profile photo',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'JPEG, PNG, or WebP · up to 650 KB',
                                style: TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 10,
                                ),
                              ),
                              Wrap(
                                spacing: 6,
                                children: [
                                  TextButton(
                                    onPressed: widget.uploadingAvatar
                                        ? null
                                        : widget.onChooseAvatar,
                                    child: Text(
                                      widget.uploadingAvatar
                                          ? 'Saving…'
                                          : 'Choose photo',
                                    ),
                                  ),
                                  if (widget.avatarData != null)
                                    TextButton(
                                      onPressed: widget.uploadingAvatar
                                          ? null
                                          : widget.onRemoveAvatar,
                                      child: const Text('Remove'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Email',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      snapshot.data![0]['email']?.toString() ?? '',
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: widget.nameController,
                      decoration: const InputDecoration(
                        labelText: 'Display name',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: widget.timezone,
                      decoration: const InputDecoration(labelText: 'Timezone'),
                      items: const [
                        DropdownMenuItem(
                          value: 'Asia/Manila',
                          child: Text('Asia/Manila'),
                        ),
                        DropdownMenuItem(
                          value: 'Asia/Singapore',
                          child: Text('Asia/Singapore'),
                        ),
                        DropdownMenuItem(
                          value: 'America/Los_Angeles',
                          child: Text('America/Los_Angeles'),
                        ),
                        DropdownMenuItem(
                          value: 'America/Chicago',
                          child: Text('America/Chicago'),
                        ),
                        DropdownMenuItem(
                          value: 'America/New_York',
                          child: Text('America/New_York'),
                        ),
                        DropdownMenuItem(
                          value: 'Europe/London',
                          child: Text('Europe/London'),
                        ),
                        DropdownMenuItem(
                          value: 'Europe/Berlin',
                          child: Text('Europe/Berlin'),
                        ),
                        DropdownMenuItem(value: 'UTC', child: Text('UTC')),
                      ],
                      onChanged: (value) {
                        if (value != null) widget.onTimezoneChanged(value);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SectionCard(
                key: _preferencesKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeading('Preferences'),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Invitation notifications'),
                      value: widget.invitationNotifications,
                      onChanged: (v) =>
                          widget.onInvitationNotificationsChanged(v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Low and critical stock alerts'),
                      subtitle: const Text(
                        'Checks for stock changes while the app is open.',
                      ),
                      value: widget.stockAlertsEnabled,
                      onChanged: widget.onStockAlertsChanged,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Prioritize low-stock items'),
                      value: widget.prioritizeLowStock,
                      onChanged: (v) => widget.onPrioritizeLowStockChanged(v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Auto-sync reports'),
                      value: widget.autoSync,
                      onChanged: (v) => widget.onAutoSyncChanged(v),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: widget.theme,
                      decoration: const InputDecoration(labelText: 'Theme'),
                      items: const [
                        DropdownMenuItem(value: 'dark', child: Text('Dark')),
                        DropdownMenuItem(value: 'light', child: Text('Light')),
                        DropdownMenuItem(
                          value: 'system',
                          child: Text('System'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) widget.onThemeChanged(v);
                      },
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: widget.currency,
                      decoration: const InputDecoration(labelText: 'Currency'),
                      items: const [
                        DropdownMenuItem(value: 'USD', child: Text('USD')),
                        DropdownMenuItem(value: 'PHP', child: Text('PHP')),
                        DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                      ],
                      onChanged: (v) {
                        if (v != null) widget.onCurrencyChanged(v);
                      },
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: widget.dateFormat,
                      decoration: const InputDecoration(
                        labelText: 'Date format',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'mdy',
                          child: Text('MM/DD/YYYY'),
                        ),
                        DropdownMenuItem(
                          value: 'dmy',
                          child: Text('DD/MM/YYYY'),
                        ),
                        DropdownMenuItem(
                          value: 'ymd',
                          child: Text('YYYY-MM-DD'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) widget.onDateFormatChanged(v);
                      },
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: widget.density,
                      decoration: const InputDecoration(
                        labelText: 'Layout density',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'comfortable',
                          child: Text('Comfortable'),
                        ),
                        DropdownMenuItem(
                          value: 'compact',
                          child: Text('Compact'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) widget.onDensityChanged(v);
                      },
                    ),
                    const Text(
                      'Preferences take effect after saving.',
                      style: TextStyle(color: AppColors.muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SectionCard(
                key: _securityKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeading('Security & privacy'),
                    const SizedBox(height: 8),
                    Text(
                      'Two-factor authentication is ${widget.mfaEnabled ? 'enabled' : 'disabled'}.',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: widget.mfaEnabled
                          ? widget.onDisableMfa
                          : widget.onStartMfa,
                      child: Text(
                        widget.mfaEnabled
                            ? 'Disable two-factor authentication'
                            : 'Set up two-factor authentication',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Login alert emails'),
                      value: widget.loginAlerts,
                      onChanged: widget.onLoginAlertsChanged,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Sign out after inactivity'),
                      value: widget.autoSignOut,
                      onChanged: widget.onAutoSignOutChanged,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Share anonymous usage analytics'),
                      value: widget.analyticsConsent,
                      onChanged: widget.onAnalyticsConsentChanged,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SectionCard(
                key: _billingKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeading('Billing & subscription'),
                    const SizedBox(height: 8),
                    const Text(
                      'Billing is not configured for this account yet. Plan and payment details will appear here when billing is connected.',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (widget.onManageOrganization != null) ...[
                SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeading('Organization'),
                      const SizedBox(height: 6),
                      const Text(
                        'Manage members, transfer ownership, or delete this organization.',
                        style: TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: widget.onManageOrganization,
                        icon: const Icon(Icons.storefront_outlined),
                        label: const Text('Manage organization'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeading('Inventory defaults'),
                    const SizedBox(height: 10),
                    TextField(
                      controller: widget.reorderPointController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Default reorder point',
                        helperText: 'Used when new inventory items are added.',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeading('Danger zone'),
                    const SizedBox(height: 6),
                    const Text(
                      'Delete your StockWise account.',
                      style: TextStyle(color: AppColors.muted),
                    ),
                    TextButton(
                      onPressed: widget.onDeleteAccount,
                      child: const Text(
                        'Delete account',
                        style: TextStyle(color: AppColors.danger),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: widget.saving ? null : widget.onSave,
                child: widget.saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save settings'),
              ),
              const SizedBox(height: 12),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeading('Change password'),
                    const SizedBox(height: 10),
                    TextField(
                      controller: widget.currentPasswordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Current password',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: widget.newPasswordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'New password',
                        helperText: 'At least 12 characters.',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: widget.confirmPasswordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Confirm new password',
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: widget.saving ? null : widget.onChangePassword,
                      child: const Text('Update password'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}
