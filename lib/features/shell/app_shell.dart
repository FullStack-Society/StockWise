import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart'
    show MissingPluginException, PlatformException;

import '../../core/models/organization.dart';
import '../../core/network/api_client.dart';
import '../../core/network/apis/organizations_api.dart';
import '../../core/network/apis/reports_api.dart';
import '../../core/network/apis/settings_api.dart';
import '../../core/preferences/app_preferences.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../dashboard/dashboard_screen.dart';
import '../inventory/inventory_screen.dart';
import '../orders/orders_screen.dart';
import '../sales/sales_screen.dart';
import '../reports/reports_screen.dart';
import '../users/users_screen.dart';
import '../settings/settings_screen.dart';
import '../notifications/stock_alert_service.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.token,
    required this.email,
    required this.name,
    required this.organization,
    required this.onSignOut,
    required this.onUnauthorized,
    required this.onRefreshOrganizations,
    required this.onWorkspaceChanged,
    this.onSelectOrganization,
  });

  final String token;
  final String email;
  final String name;
  final Organization organization;
  final VoidCallback onSignOut;
  final VoidCallback onUnauthorized;
  final VoidCallback onRefreshOrganizations;
  final VoidCallback onWorkspaceChanged;
  final VoidCallback? onSelectOrganization;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  static String? _publishedLoginToken;
  final _api = OrganizationsApi(ApiClient());
  final _reportsApi = ReportsApi(ApiClient());
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selected = 0;
  final _settingsApi = SettingsApi(ApiClient());
  int _syncRevision = 0;
  final Set<int> _visited = {0};
  AppPreferences? _preferences;
  Timer? _idleTimer;
  Timer? _autoSyncTimer;
  Timer? _presenceTimer;
  Timer? _stockAlertTimer;
  int _notificationCount = 0;
  String? _settingsSection;
  bool _notificationCountInFlight = false;
  bool _notificationCountErrorShown = false;
  bool? _lastInvitationNotifications;
  bool _idleSignOutEnabled = false;
  bool _autoSyncEnabled = false;
  bool _presenceInFlight = false;
  bool _presenceErrorShown = false;
  bool _trackingErrorShown = false;
  bool _stockAlertInFlight = false;
  bool _stockAlertErrorShown = false;
  bool? _lastAnalyticsConsent;
  bool? _lastStockAlertsEnabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _preferences = AppPreferencesScope.of(context);
    _syncPreferenceTimers();
    final invitationNotifications = _preferences!.invitationNotifications;
    if (_lastInvitationNotifications != null &&
        _lastInvitationNotifications != invitationNotifications) {
      _refreshNotificationCount();
    }
    _lastInvitationNotifications = invitationNotifications;
    final stockAlertsEnabled = _preferences!.stockAlertsEnabled;
    if (_lastStockAlertsEnabled != stockAlertsEnabled) {
      _lastStockAlertsEnabled = stockAlertsEnabled;
      if (stockAlertsEnabled) {
        StockAlertService.instance.onNotificationTap = () => _select(1);
        _checkStockAlerts();
      } else {
        StockAlertService.instance.resetBaseline();
      }
    }
    final analyticsConsent = _preferences!.analyticsConsent;
    if (_lastAnalyticsConsent == false && analyticsConsent) {
      _recordPageView(_selected);
    }
    _lastAnalyticsConsent = analyticsConsent;
  }

  void _syncPreferenceTimers() {
    final preferences = _preferences!;
    if (_idleSignOutEnabled != preferences.autoSignOutIdle) {
      _idleSignOutEnabled = preferences.autoSignOutIdle;
      _idleTimer?.cancel();
      if (_idleSignOutEnabled) _resetIdleTimer();
    }
    if (_autoSyncEnabled != preferences.autoSyncReports) {
      _autoSyncEnabled = preferences.autoSyncReports;
      _autoSyncTimer?.cancel();
      if (_autoSyncEnabled) {
        _autoSyncTimer = Timer.periodic(const Duration(minutes: 15), (_) {
          final isDashboardOrReports = _selected == 0 || _selected == 4;
          if (mounted &&
              isDashboardOrReports &&
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed) {
            setState(() => _syncRevision++);
          }
        });
      }
    }
  }

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    if (_idleSignOutEnabled) {
      _idleTimer = Timer(const Duration(minutes: 30), widget.onSignOut);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _idleTimer?.cancel();
    _autoSyncTimer?.cancel();
    _presenceTimer?.cancel();
    _stockAlertTimer?.cancel();
    super.dispose();
  }

  static const _items = <_NavItem>[
    _NavItem('Dashboard', Icons.dashboard_outlined),
    _NavItem('Inventory', Icons.inventory_2_outlined),
    _NavItem('Orders', Icons.receipt_long_outlined),
    _NavItem('Sales', Icons.point_of_sale_outlined),
    _NavItem('Reports', Icons.bar_chart_outlined),
    _NavItem('Users', Icons.group_outlined),
    _NavItem('Settings', Icons.settings_outlined),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadAccountPreferences();
    _refreshNotificationCount();
    _recordPageView(0);
    _heartbeat();
    if (widget.organization.role != 'owner' &&
        _publishedLoginToken != widget.token) {
      _publishedLoginToken = widget.token;
      _publishMemberLogin();
    }
    _presenceTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _heartbeat();
      }
    });
    _stockAlertTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _checkStockAlerts();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _heartbeat();
      _refreshNotificationCount();
      _checkStockAlerts();
    }
  }

  Future<void> _checkStockAlerts() async {
    if (_preferences?.stockAlertsEnabled != true ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        _stockAlertInFlight) {
      return;
    }
    _stockAlertInFlight = true;
    StockAlertService.instance.onNotificationTap = () => _select(1);
    try {
      await StockAlertService.instance.initialize();
      await StockAlertService.instance.check(
        widget.token,
        widget.organization.id,
      );
      _stockAlertErrorShown = false;
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        widget.onUnauthorized();
      } else if (mounted && !_stockAlertErrorShown) {
        _stockAlertErrorShown = true;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Stock alerts could not refresh: ${error.message}'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } on PlatformException catch (error) {
      if (mounted && !_stockAlertErrorShown) {
        _stockAlertErrorShown = true;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Stock alerts are unavailable: ${error.message}'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } on MissingPluginException catch (error) {
      if (mounted && !_stockAlertErrorShown) {
        _stockAlertErrorShown = true;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Stock alerts are unavailable: $error'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      _stockAlertInFlight = false;
    }
  }

  Future<void> _heartbeat() async {
    if (_presenceInFlight) return;
    _presenceInFlight = true;
    try {
      await _api.heartbeat(widget.token, widget.organization.id);
      _presenceErrorShown = false;
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        widget.onUnauthorized();
      } else if (mounted && !_presenceErrorShown) {
        _presenceErrorShown = true;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not update online status: ${error.message}'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      _presenceInFlight = false;
    }
  }

  Future<void> _refreshNotificationCount() async {
    if (_notificationCountInFlight) return;
    _notificationCountInFlight = true;
    try {
      final invitationsFuture = _api.invitations(widget.token, widget.email);
      final leaveNotificationsFuture = _api.leaveNotifications(
        widget.token,
        widget.email,
      );
      final canReceiveLoginNotifications =
          widget.organization.role == 'owner' ||
          widget.organization.role == 'manager';
      final loginNotificationsFuture = canReceiveLoginNotifications
          ? _api.loginNotifications(widget.token, widget.organization.id)
          : Future.value(const <Map<String, dynamic>>[]);
      final results = await Future.wait([
        invitationsFuture,
        leaveNotificationsFuture,
        loginNotificationsFuture,
      ]);
      final invitationCount = _preferences?.invitationNotifications == false
          ? 0
          : results[0].length;
      final activityCount = results[1]
          .where((notification) => notification['read_at'] == null)
          .length;
      final loginCount = results[2]
          .where((notification) => notification['read_at'] == null)
          .length;
      if (mounted) {
        setState(() {
          _notificationCount = invitationCount + activityCount + loginCount;
        });
      }
      _notificationCountErrorShown = false;
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        widget.onUnauthorized();
      } else if (mounted && !_notificationCountErrorShown) {
        _notificationCountErrorShown = true;
        _showNotificationError(error);
      }
    } finally {
      _notificationCountInFlight = false;
    }
  }

  Future<void> _publishMemberLogin() async {
    try {
      await _api.publishMemberLogin(widget.token, widget.organization.id);
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        widget.onUnauthorized();
        return;
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not publish login notification: ${error.message}',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _recordPageView(int index) async {
    if (_preferences?.analyticsConsent != true) return;
    const pageNames = <int, String>{
      0: 'dashboard',
      1: 'inventory',
      2: 'orders',
      4: 'reports',
      5: 'users',
      6: 'settings',
    };
    final page = pageNames[index];
    if (page == null) return;
    try {
      await _reportsApi.recordPageView(
        widget.token,
        widget.organization.id,
        page,
      );
      _trackingErrorShown = false;
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        widget.onUnauthorized();
      } else if (mounted && !_trackingErrorShown) {
        _trackingErrorShown = true;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not record anonymous app usage: ${error.message}',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _loadAccountPreferences() async {
    try {
      final profileFuture = _settingsApi.settings(widget.token);
      final securityFuture = _settingsApi.securityPreferences(widget.token);
      final profile = await profileFuture;
      final security = await securityFuture;
      if (!mounted) return;
      _preferences?.update(
        theme: profile['theme']?.toString(),
        dateFormat: profile['date_format']?.toString(),
        currency: profile['currency']?.toString(),
        density: profile['density']?.toString(),
        autoSyncReports: profile['auto_sync_reports'] == true,
        invitationNotifications: profile['invitation_notifications'] != false,
        prioritizeLowStock: profile['prioritize_low_stock'] != false,
        autoSignOutIdle: security['auto_sign_out_idle'] == true,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        widget.onUnauthorized();
        return;
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not load account preferences: ${error.message}',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
    try {
      final analyticsConsent = await _settingsApi.usageAnalyticsConsent(
        widget.token,
      );
      if (!mounted) return;
      _lastAnalyticsConsent = analyticsConsent;
      _preferences?.update(analyticsConsent: analyticsConsent);
      if (analyticsConsent) _recordPageView(_selected);
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        widget.onUnauthorized();
        return;
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not load usage analytics consent: ${error.message}',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  void _select(int index) {
    setState(() {
      _selected = index;
      _visited.add(index);
    });
    _recordPageView(index);
    _resetIdleTimer();
    Navigator.of(context).maybePop();
  }

  Widget _page(int index) {
    final organizationId = widget.organization.id;
    switch (index) {
      case 0:
        return DashboardScreen(
          key: ValueKey('$organizationId-$_syncRevision'),
          token: widget.token,
          organizationId: organizationId,
          organizationName: widget.organization.name,
          onOpenInventory: () => _select(1),
          onOpenOrders: () => _select(2),
          onUnauthorized: widget.onUnauthorized,
        );
      case 1:
        return InventoryScreen(
          key: ValueKey(organizationId),
          token: widget.token,
          organizationId: organizationId,
        );
      case 2:
        return OrdersScreen(
          key: ValueKey(organizationId),
          token: widget.token,
          organizationId: organizationId,
        );
      case 3:
        return SalesScreen(
          key: ValueKey(organizationId),
          token: widget.token,
          organizationId: organizationId,
          role: widget.organization.role,
        );
      case 4:
        return ReportsScreen(
          key: ValueKey('$organizationId-$_syncRevision'),
          token: widget.token,
          organizationId: organizationId,
          role: widget.organization.role,
        );
      case 5:
        return UsersScreen(
          key: ValueKey(organizationId),
          token: widget.token,
          email: widget.email,
          organizationId: organizationId,
          role: widget.organization.role,
          organizationName: widget.organization.name,
          onWorkspaceChanged: widget.onWorkspaceChanged,
        );
      case 6:
        return SettingsScreen(
          key: ValueKey(organizationId),
          token: widget.token,
          initialSection: _settingsSection,
          onAccountDeleted: widget.onSignOut,
          onManageOrganization: widget.organization.role == 'owner'
              ? () => _select(5)
              : null,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  void _onDestinationSelected(int index) {
    _select(index);
  }

  Future<void> _openCommandSearch() async {
    final items = _commandItems.where((item) {
      if (item.roles != null && !item.roles!.contains(widget.organization.role)) {
        return false;
      }
      if (widget.organization.role == 'staff' &&
          (item.pageIndex == 4 || item.pageIndex == 6)) {
        return false;
      }
      return true;
    }).toList();
    final selection = await showSearch<_CommandSearchItem?>(
      context: context,
      delegate: _CommandSearchDelegate(items),
    );
    if (!mounted || selection == null) return;
    _settingsSection = selection.settingsSection;
    _select(selection.pageIndex);
  }

  Future<void> _notifications() async {
    try {
      final invitations = await _api.invitations(widget.token, widget.email);
      final leaveNotifications = await _api.leaveNotifications(
        widget.token,
        widget.email,
      );
      final loginNotifications =
          widget.organization.role == 'owner' ||
              widget.organization.role == 'manager'
          ? await _api.loginNotifications(widget.token, widget.organization.id)
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => StatefulBuilder(
          builder: (context, updateSheet) => SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * .78,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Notifications',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  const _NotificationHeading('Invitations'),
                  if (invitations.isEmpty)
                    const _NotificationEmpty('No pending invitations.'),
                  for (final invitation in invitations)
                    Card(
                      child: ListTile(
                        title: Text(
                          '${invitation['organization_name'] ?? 'Organization'}',
                        ),
                        subtitle: Text(
                          '${invitation['role'] ?? 'staff'} · invited by ${invitation['invited_by_email'] ?? 'organization owner'}',
                        ),
                        trailing: Wrap(
                          children: [
                            IconButton(
                              tooltip: 'Decline invitation',
                              onPressed: () => _respondInvitation(
                                invitation,
                                false,
                                sheetContext,
                              ),
                              icon: const Icon(Icons.close),
                            ),
                            IconButton(
                              tooltip: 'Accept invitation',
                              onPressed: () => _respondInvitation(
                                invitation,
                                true,
                                sheetContext,
                              ),
                              icon: const Icon(
                                Icons.check,
                                color: AppColors.success,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  const _NotificationHeading('Organization activity'),
                  if (leaveNotifications.isEmpty)
                    const _NotificationEmpty('No membership activity.'),
                  for (final notification in leaveNotifications)
                    Card(
                      child: ListTile(
                        title: Text(
                          '${notification['actor_name'] ?? 'A member'} left ${notification['organization_name'] ?? 'an organization'}',
                        ),
                        subtitle: Text(
                          '${notification['actor_email'] ?? ''} · ${notification['created_at'] ?? ''}',
                        ),
                        trailing: Wrap(
                          children: [
                            if (notification['read_at'] == null)
                              IconButton(
                                tooltip: 'Mark as read',
                                onPressed: () async {
                                  try {
                                    await _api.markLeaveNotificationRead(
                                      widget.token,
                                      widget.email,
                                      int.parse(
                                        '${notification['notification_id']}',
                                      ),
                                    );
                                    if (!sheetContext.mounted) return;
                                    updateSheet(() {
                                      notification['read_at'] = DateTime.now()
                                          .toIso8601String();
                                    });
                                  } on ApiException catch (error) {
                                    if (sheetContext.mounted) {
                                      _showNotificationError(error);
                                    }
                                  }
                                },
                                icon: const Icon(Icons.done),
                              ),
                            IconButton(
                              tooltip: 'Delete notification',
                              onPressed: () async {
                                try {
                                  await _api.deleteLeaveNotification(
                                    widget.token,
                                    widget.email,
                                    int.parse(
                                      '${notification['notification_id']}',
                                    ),
                                  );
                                  if (!sheetContext.mounted) return;
                                  updateSheet(
                                    () =>
                                        leaveNotifications.remove(notification),
                                  );
                                } on ApiException catch (error) {
                                  if (sheetContext.mounted) {
                                    _showNotificationError(error);
                                  }
                                }
                              },
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (widget.organization.role == 'owner' ||
                      widget.organization.role == 'manager') ...[
                    const SizedBox(height: 10),
                    const _NotificationHeading('Member logins'),
                    if (loginNotifications.isEmpty)
                      const _NotificationEmpty('No member login activity.'),
                    for (final notification in loginNotifications)
                      Card(
                        child: ListTile(
                          title: Text(
                            '${notification['actor_name'] ?? 'A member'} signed in',
                          ),
                          subtitle: Text(
                            '${notification['actor_role'] ?? 'staff'} · ${notification['created_at'] ?? ''}',
                          ),
                          trailing: notification['read_at'] == null
                              ? IconButton(
                                  tooltip: 'Mark as read',
                                  onPressed: () async {
                                    try {
                                      await _api.markLoginNotificationRead(
                                        widget.token,
                                        widget.organization.id,
                                        int.parse(
                                          '${notification['notification_id']}',
                                        ),
                                      );
                                      if (!sheetContext.mounted) return;
                                      updateSheet(() {
                                        notification['read_at'] = DateTime.now()
                                            .toIso8601String();
                                      });
                                    } on ApiException catch (error) {
                                      if (sheetContext.mounted) {
                                        _showNotificationError(error);
                                      }
                                    }
                                  },
                                  icon: const Icon(Icons.done),
                                )
                              : const Icon(
                                  Icons.check,
                                  color: AppColors.success,
                                ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
      if (mounted) {
        await _refreshNotificationCount();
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
    }
  }

  void _showNotificationError(ApiException error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error.message), backgroundColor: AppColors.danger),
    );
  }

  Future<void> _respondInvitation(
    Map<String, dynamic> invitation,
    bool accept,
    BuildContext sheetContext,
  ) async {
    try {
      await _api.respondToInvitation(
        widget.token,
        int.parse('${invitation['invitation_id']}'),
        widget.email,
        accept,
      );
      if (sheetContext.mounted) Navigator.pop(sheetContext);
      widget.onRefreshOrganizations();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              accept ? 'Invitation accepted.' : 'Invitation declined.',
            ),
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact = screenWidth < 380;
    final compactHeader = screenWidth < 440;
    return Listener(
      onPointerDown: (_) => _resetIdleTimer(),
      onPointerMove: (_) => _resetIdleTimer(),
      child: Scaffold(
        key: _scaffoldKey,
        appBar: AppBar(
          titleSpacing: 16,
          title: Row(
            children: [
              const BrandMark(compact: true),
              if (!compactHeader) ...[
                const SizedBox(width: 10),
                const Text(
                  'StockWise',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ],
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Search pages and settings',
              onPressed: _openCommandSearch,
              icon: const Icon(Icons.search),
            ),
            IconButton(
              tooltip: _notificationCount == 0
                  ? 'Notifications'
                  : 'Notifications, $_notificationCount unread',
              onPressed: _notifications,
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(Icons.notifications_outlined),
                  if (_notificationCount > 0)
                    Positioned(
                      top: -8,
                      right: -9,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 16),
                        height: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: AppColors.danger,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Center(
                          child: Text(
                            _notificationCount > 9
                                ? '9+'
                                : '$_notificationCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (widget.onSelectOrganization != null)
              IconButton(
                tooltip: 'Switch organization',
                onPressed: widget.onSelectOrganization,
                icon: const Icon(Icons.swap_horiz),
              ),
            IconButton(
              tooltip: 'Sign out',
              onPressed: widget.onSignOut,
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        drawer: Drawer(
          backgroundColor: AppColors.sidebar,
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const BrandMark(),
                      const SizedBox(height: 16),
                      Text(
                        widget.organization.name,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${widget.name} · ${widget.email}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 12,
                    ),
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      if (widget.organization.role == 'staff' &&
                          (item.label == 'Reports' ||
                              item.label == 'Settings')) {
                        return const SizedBox.shrink();
                      }
                      final active = _selected == index;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: ListTile(
                          selected: active,
                          selectedTileColor: Colors.white.withValues(
                            alpha: .06,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                            side: BorderSide(
                              color: active
                                  ? AppColors.border
                                  : Colors.transparent,
                            ),
                          ),
                          leading: Icon(
                            item.icon,
                            color: active ? AppColors.accent : AppColors.muted,
                          ),
                          title: Text(
                            item.label,
                            style: TextStyle(
                              color: active ? AppColors.text : AppColors.muted,
                              fontSize: 14,
                            ),
                          ),
                          onTap: () => _select(index),
                        ),
                      );
                    },
                  ),
                ),
                const Divider(height: 1),
              ],
            ),
          ),
        ),
        body: IndexedStack(
          index: _selected,
          children: List.generate(
            _items.length,
            (index) => _visited.contains(index)
                ? _page(index)
                : const SizedBox.shrink(),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selected < 3 ? _selected : 3,
          onDestinationSelected: _onDestinationSelected,
          destinations: [
            for (final item in _items.take(4))
              NavigationDestination(
                icon: Icon(item.icon),
                selectedIcon: Icon(item.icon, color: AppColors.accent),
                label: compact && item.label == 'Inventory'
                    ? 'Stock'
                    : item.label,
              ),
          ],
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon);
  final String label;
  final IconData icon;
}

class _NotificationHeading extends StatelessWidget {
  const _NotificationHeading(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      label,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

class _NotificationEmpty extends StatelessWidget {
  const _NotificationEmpty(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      label,
      style: const TextStyle(color: AppColors.muted, fontSize: 12),
    ),
  );
}

const _commandItems = <_CommandSearchItem>[
  _CommandSearchItem(
    'Dashboard',
    'Overview and stock summary',
    'home overview stats recent activity',
    0,
  ),
  _CommandSearchItem(
    'Inventory',
    'Manage products, stock, categories, and imports',
    'products stock categories items add import export',
    1,
  ),
  _CommandSearchItem(
    'Orders',
    'Create purchase orders and receive deliveries',
    'purchase order supplier delivery receive stock',
    2,
  ),
  _CommandSearchItem(
    'Sales',
    'Checkout, scan products, and review sales',
    'point of sale checkout barcode scan payment',
    3,
  ),
  _CommandSearchItem(
    'Reports',
    'Inventory reports and trends',
    'analytics charts movement export',
    4,
    roles: {'owner', 'manager'},
  ),
  _CommandSearchItem(
    'Users and permissions',
    'Manage team members, roles, and invitations',
    'team members staff manager owner invite access roles permissions',
    5,
  ),
  _CommandSearchItem(
    'Settings',
    'Account settings',
    'preferences profile security organization billing account',
    6,
    roles: {'owner', 'manager'},
    settingsSection: 'Profile',
  ),
  _CommandSearchItem(
    'Personal profile',
    'Name, email, and account details',
    'settings user account personal name email',
    6,
    roles: {'owner', 'manager'},
    settingsSection: 'Profile',
  ),
  _CommandSearchItem(
    'Organization settings',
    'Change the organization name and workspace settings',
    'settings company workspace organization name',
    6,
    roles: {'owner'},
    settingsSection: 'Security & Privacy',
  ),
  _CommandSearchItem(
    'Preferences and appearance',
    'Theme, date format, currency, and display density',
    'settings preferences appearance display theme dark light system date currency density',
    6,
    roles: {'owner', 'manager'},
    settingsSection: 'Preferences',
  ),
  _CommandSearchItem(
    'Notifications',
    'Invitation and stock alert preferences',
    'settings notifications invitation membership stock alerts',
    6,
    roles: {'owner', 'manager'},
    settingsSection: 'Preferences',
  ),
  _CommandSearchItem(
    'Inventory defaults',
    'Stock thresholds and inventory display behavior',
    'settings inventory defaults low stock critical reorder prioritize',
    6,
    roles: {'owner', 'manager'},
    settingsSection: 'Preferences',
  ),
  _CommandSearchItem(
    'Security and privacy',
    'Password, two-factor authentication, and account privacy',
    'settings security password privacy account',
    6,
    roles: {'owner', 'manager'},
    settingsSection: 'Security & Privacy',
  ),
  _CommandSearchItem(
    'Billing and subscription',
    'Subscription details and billing history',
    'settings billing subscription plan payment invoice receipt',
    6,
    roles: {'owner'},
    settingsSection: 'Billing',
  ),
];

class _CommandSearchItem {
  const _CommandSearchItem(
    this.label,
    this.detail,
    this.keywords,
    this.pageIndex, {
    this.roles,
    this.settingsSection,
  });

  final String label;
  final String detail;
  final String keywords;
  final int pageIndex;
  final Set<String>? roles;
  final String? settingsSection;

  bool matches(String query) {
    final terms = query.toLowerCase().trim().split(RegExp(r'\s+'));
    final searchable = '$label $detail $keywords'.toLowerCase();
    return terms.every((term) => term.isEmpty || searchable.contains(term));
  }
}

class _CommandSearchDelegate extends SearchDelegate<_CommandSearchItem?> {
  _CommandSearchDelegate(this.items);

  final List<_CommandSearchItem> items;

  @override
  String get searchFieldLabel => 'Search pages and settings';

  @override
  List<Widget> buildActions(BuildContext context) => [
    if (query.isNotEmpty)
      IconButton(
        tooltip: 'Clear search',
        onPressed: () => query = '',
        icon: const Icon(Icons.clear),
      ),
  ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
    tooltip: 'Close search',
    onPressed: () => close(context, null),
    icon: const Icon(Icons.arrow_back),
  );

  @override
  Widget buildResults(BuildContext context) => _buildResults(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildResults(context);

  Widget _buildResults(BuildContext context) {
    final results = items.where((item) => item.matches(query)).take(12).toList();
    if (results.isEmpty) {
      return const Center(child: Text('No pages or settings match your search.'));
    }
    return ListView.separated(
      itemCount: results.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = results[index];
        return ListTile(
          leading: const Icon(Icons.search),
          title: Text(item.label),
          subtitle: Text(item.detail),
          onTap: () => close(context, item),
        );
      },
    );
  }
}
