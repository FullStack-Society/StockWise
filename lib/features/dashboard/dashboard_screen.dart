import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';
import 'dashboard_repository.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.token,
    required this.organizationId,
    required this.organizationName,
    required this.onOpenInventory,
    required this.onOpenOrders,
    required this.onUnauthorized,
    this.repository,
  });

  final String token;
  final int organizationId;
  final String organizationName;
  final VoidCallback onOpenInventory;
  final VoidCallback onOpenOrders;
  final VoidCallback onUnauthorized;
  final DashboardRepository? repository;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<DashboardData> _data;
  late final _repository =
      widget.repository ?? DashboardRepository(ApiClient());
  int _days = 7;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.organizationId != widget.organizationId ||
        oldWidget.token != widget.token) {
      _refresh();
    }
  }

  void _refresh() => _data = _repository.load(
    token: widget.token,
    organizationId: widget.organizationId,
    days: _days,
  );

  void _showStockAlerts(List<Map<String, dynamic>> products) {
    if (products.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .65,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Text(
                  'Stock alerts (${products.length})',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final product = products[index];
                    final quantity = _number(product['quantity']);
                    final reorderPoint = _number(product['reorder_point']);
                    return ListTile(
                      leading: Icon(
                        quantity <= 0
                            ? Icons.error_outline
                            : Icons.warning_amber_outlined,
                        color: AppColors.danger,
                      ),
                      title: Text(
                        product['product_name']?.toString() ?? 'Product',
                      ),
                      subtitle: Text(
                        '${product['sku'] ?? 'No SKU'} · $quantity in stock · reorder point $reorderPoint',
                      ),
                      trailing: Text(
                        quantity <= 0 ? 'Critical' : 'Low stock',
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontSize: 11,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<DashboardData>(
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        final error = snapshot.error;
        if (error is ApiException && error.statusCode == 401) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => widget.onUnauthorized(),
          );
        }
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  color: AppColors.accent,
                  size: 36,
                ),
                const SizedBox(height: 12),
                const Text('Unable to load your dashboard'),
                const SizedBox(height: 7),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => setState(_refresh),
                  icon: const Icon(Icons.refresh, size: 17),
                  label: const Text('Try again'),
                ),
              ],
            ),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final data = snapshot.data!;
      return RefreshIndicator(
        onRefresh: () async => setState(_refresh),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dashboard',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontSize: 26, letterSpacing: -.5),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${widget.organizationName} · Inventory and purchase activity at a glance.',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 20),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth > 620 ? 3 : 2;
                      final width =
                          (constraints.maxWidth - ((columns - 1) * 10)) /
                          columns;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _StatCard(
                            label: 'Total stock',
                            value: data.totalUnits,
                            note: 'Units across inventory',
                            icon: Icons.inventory_2_outlined,
                            width: width,
                            onTap: widget.onOpenInventory,
                          ),
                          _StatCard(
                            label: 'Low stock items',
                            value: data.lowStockCount,
                            note: 'Items at or below reorder point',
                            icon: Icons.warning_amber_outlined,
                            width: width,
                            onTap: widget.onOpenInventory,
                          ),
                          _StatCard(
                            label: 'Critical',
                            value: data.criticalCount,
                            note: 'Items with no stock',
                            icon: Icons.error_outline,
                            width: columns == 2 ? constraints.maxWidth : width,
                            danger: true,
                            onTap: widget.onOpenInventory,
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  _StockFlowCard(
                    days: data.flowDays,
                    selectedDays: _days,
                    onDaysChanged: (days) => setState(() {
                      _days = days;
                      _refresh();
                    }),
                  ),
                  const SizedBox(height: 14),
                  _RecentInventoryCard(
                    products: data.recentProducts,
                    onOpenInventory: widget.onOpenInventory,
                  ),
                  const SizedBox(height: 14),
                  _LowStockCard(
                    products: data.stockAlertProducts,
                    onShowProducts: () =>
                        _showStockAlerts(data.stockAlertProducts),
                    openOrders: data.openOrdersCount,
                    onOpenOrders: widget.onOpenOrders,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.note,
    required this.icon,
    required this.width,
    required this.onTap,
    this.danger = false,
  });
  final String label, note;
  final int value;
  final IconData icon;
  final double width;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: InkWell(
      onTap: onTap,
      child: SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Eyebrow(label)),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft,
                    border: Border.all(color: AppColors.accent),
                  ),
                  child: Icon(icon, size: 16, color: AppColors.accent),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value.toString(),
              style: TextStyle(
                fontSize: 29,
                height: 1,
                fontWeight: FontWeight.w700,
                color: danger ? AppColors.danger : AppColors.text,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              note,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: AppColors.muted),
            ),
          ],
        ),
      ),
    ),
  );
}

class _StockFlowCard extends StatelessWidget {
  const _StockFlowCard({
    required this.days,
    required this.selectedDays,
    required this.onDaysChanged,
  });
  final List<Map<String, dynamic>> days;
  final int selectedDays;
  final ValueChanged<int> onDaysChanged;

  @override
  Widget build(BuildContext context) {
    final visible = days.length > selectedDays
        ? days.sublist(days.length - selectedDays)
        : days;
    final maxValue = visible.fold<int>(
      1,
      (max, row) => max > _number(row['units_received'])
          ? max
          : _number(row['units_received']),
    );
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            'Stock flow',
            trailing: DropdownButton<int>(
              value: selectedDays,
              isDense: true,
              onChanged: (value) {
                if (value != null) onDaysChanged(value);
              },
              items: const [
                DropdownMenuItem(value: 7, child: Text('7 days')),
                DropdownMenuItem(value: 14, child: Text('14 days')),
                DropdownMenuItem(value: 30, child: Text('30 days')),
              ],
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Stock received each day',
            style: TextStyle(color: AppColors.muted, fontSize: 11),
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 110,
            child: visible.isEmpty
                ? const Center(
                    child: Text(
                      'No stock movements yet.',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final row in visible)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Container(
                              height:
                                  8 +
                                  92 *
                                      _number(row['units_received']) /
                                      maxValue,
                              color: AppColors.accent.withValues(alpha: .8),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 10),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _Legend(color: AppColors.accent, label: 'Incoming stock (units)'),
            ],
          ),
        ],
      ),
    );
  }
}

int _number(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(width: 7, height: 7, color: color),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 10)),
    ],
  );
}

class _RecentInventoryCard extends StatelessWidget {
  const _RecentInventoryCard({
    required this.products,
    required this.onOpenInventory,
  });
  final List<Map<String, dynamic>> products;
  final VoidCallback onOpenInventory;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(
          'Recent inventory',
          trailing: TextButton(
            onPressed: onOpenInventory,
            child: const Text('View all'),
          ),
        ),
        const SizedBox(height: 8),
        if (products.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No recent inventory receipts.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
        for (final product in products)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: const Icon(
                    Icons.inventory_2_outlined,
                    size: 17,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product['product_name']?.toString() ?? 'Product',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        product['sku']?.toString() ?? '',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  product['quantity']?.toString() ?? '0',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 5),
                const Text(
                  'units',
                  style: TextStyle(color: AppColors.muted, fontSize: 10),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _LowStockCard extends StatelessWidget {
  const _LowStockCard({
    required this.products,
    required this.onShowProducts,
    required this.openOrders,
    required this.onOpenOrders,
  });
  final List<Map<String, dynamic>> products;
  final VoidCallback onShowProducts;
  final int openOrders;
  final VoidCallback onOpenOrders;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeading('Stock alerts'),
        const SizedBox(height: 12),
        InkWell(
          onTap: products.isEmpty ? null : onShowProducts,
          child: Ink(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: .08),
              border: Border.all(
                color: AppColors.danger.withValues(alpha: .35),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_outlined,
                  color: AppColors.danger,
                  size: 19,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    _stockAlertSummary(products.length),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                if (products.isNotEmpty)
                  const Icon(Icons.chevron_right, color: AppColors.muted),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: onOpenOrders,
            icon: const Icon(Icons.receipt_long_outlined, size: 17),
            label: Text('$openOrders open purchase orders'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.accent,
              side: const BorderSide(color: AppColors.accent),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.zero,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

String _stockAlertSummary(int count) {
  if (count == 0) return 'All products are above their reorder point.';
  if (count == 1) return '1 product is at or below its reorder point.';
  return '$count products are at or below their reorder points.';
}
