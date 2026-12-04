import 'package:material_ui/material_ui.dart';

import '../../core/models/organization.dart';
import '../../core/network/api_client.dart';
import '../../core/network/workspace_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import '../dashboard/dashboard_screen.dart';
import '../inventory/inventory_screen.dart';
import '../orders/orders_screen.dart';
import '../sales/sales_screen.dart';
import '../reports/reports_screen.dart';
import '../users/users_screen.dart';
import '../settings/settings_screen.dart';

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

class _AppShellState extends State<AppShell> {
  final _api = WorkspaceApi(ApiClient());
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selected = 0;
  final Set<int> _visited = {0};

  static const _items = <_NavItem>[
    _NavItem('Dashboard', Icons.dashboard_outlined),
    _NavItem('Inventory', Icons.inventory_2_outlined),
    _NavItem('Orders', Icons.receipt_long_outlined),
    _NavItem('Sales', Icons.point_of_sale_outlined),
    _NavItem('Reports', Icons.bar_chart_outlined),
    _NavItem('Users', Icons.group_outlined),
    _NavItem('Settings', Icons.settings_outlined),
  ];

  void _select(int index) {
    setState(() {
      _selected = index;
      _visited.add(index);
    });
    Navigator.of(context).maybePop();
  }

  Widget _page(int index) {
    final organizationId = widget.organization.id;
    switch (index) {
      case 0:
        return DashboardScreen(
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
          key: ValueKey(organizationId),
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
          onAccountDeleted: widget.onSignOut,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  void _onDestinationSelected(int index) {
    if (index == 3) {
      _scaffoldKey.currentState?.openDrawer();
      return;
    }
    _select(index);
  }

  Future<void> _invitations() async {
    try {
      final invitations = await _api.invitations(widget.token, widget.email);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .7,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Invitations',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                if (invitations.isEmpty)
                  const Text(
                    'No pending invitations.',
                    style: TextStyle(color: AppColors.muted),
                  ),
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
                            onPressed: () =>
                                _respondInvitation(invitation, false, context),
                            icon: const Icon(Icons.close),
                          ),
                          IconButton(
                            tooltip: 'Accept invitation',
                            onPressed: () =>
                                _respondInvitation(invitation, true, context),
                            icon: const Icon(
                              Icons.check,
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    } on ApiException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.danger,
          ),
        );
    }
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
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              accept ? 'Invitation accepted.' : 'Invitation declined.',
            ),
            backgroundColor: AppColors.success,
          ),
        );
    } on ApiException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.danger,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 380;
    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            const BrandMark(compact: true),
            const SizedBox(width: 10),
            const Text(
              'StockWise',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Invitations',
            onPressed: _invitations,
            icon: const Icon(Icons.notifications_outlined),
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
                        (item.label == 'Reports' || item.label == 'Settings')) {
                      return const SizedBox.shrink();
                    }
                    final active = _selected == index;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: ListTile(
                        selected: active,
                        selectedTileColor: Colors.white.withValues(alpha: .06),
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
          (index) =>
              _visited.contains(index) ? _page(index) : const SizedBox.shrink(),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selected < 3 ? _selected : 3,
        onDestinationSelected: _onDestinationSelected,
        destinations: [
          for (final item in _items.take(3))
            NavigationDestination(
              icon: Icon(item.icon),
              selectedIcon: Icon(item.icon, color: AppColors.accent),
              label: compact && item.label == 'Inventory'
                  ? 'Stock'
                  : item.label,
            ),
          const NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
        ],
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon);
  final String label;
  final IconData icon;
}
