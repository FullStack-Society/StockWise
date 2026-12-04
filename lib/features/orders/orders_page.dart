import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';

/// Orders presentation. The screen provides loaded orders and mutation actions.
class OrdersPage extends StatelessWidget {
  const OrdersPage({
    super.key,
    required this.orders,
    required this.onRefresh,
    required this.onCreate,
    required this.onHistory,
    required this.onReceive,
    required this.onDelete,
  });

  final Future<List<Map<String, dynamic>>> orders;
  final Future<void> Function() onRefresh;
  final VoidCallback onCreate;
  final VoidCallback onHistory;
  final void Function(Map<String, dynamic> order, Map<String, dynamic> item)
  onReceive;
  final ValueChanged<Map<String, dynamic>> onDelete;

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: orders,
    builder: (context, snapshot) => RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Orders', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          const Text(
            'Track ordered quantities and receive deliveries into inventory.',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onHistory,
                icon: const Icon(Icons.history),
                label: const Text('History'),
              ),
              FilledButton.icon(
                onPressed: onCreate,
                icon: const Icon(Icons.add),
                label: const Text('Create order'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (snapshot.hasData) _orderStats(snapshot.data!),
          if (snapshot.hasData) const SizedBox(height: 10),
          if (snapshot.hasError)
            SectionCard(
              child: Column(
                children: [
                  Text(
                    snapshot.error.toString(),
                    style: const TextStyle(color: AppColors.danger),
                  ),
                  TextButton(onPressed: onRefresh, child: const Text('Retry')),
                ],
              ),
            ),
          if (snapshot.connectionState == ConnectionState.waiting)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (snapshot.hasData && snapshot.data!.isEmpty)
            const SectionCard(
              child: Column(
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 30,
                    color: AppColors.muted,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'No purchase order yet',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Orders stay separate from on-hand inventory until you receive them.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          for (final order in snapshot.data ?? const <Map<String, dynamic>>[])
            OrderCard(
              order: order,
              onReceive: (item) => onReceive(order, item),
              onDelete: () => onDelete(order),
            ),
        ],
      ),
    ),
  );

  Widget _orderStats(List<Map<String, dynamic>> rows) {
    final open = rows
        .where((order) => '${order['status']}'.toLowerCase() != 'received')
        .length;
    final pending = rows.fold<int>(0, (sum, order) {
      final items = order['items'] as List? ?? const [];
      return sum +
          items.whereType<Map>().fold<int>(
            0,
            (subtotal, item) =>
                subtotal + (int.tryParse('${item['quantity_remaining']}') ?? 0),
          );
    });
    return SectionCard(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          OrderMetric(label: 'Orders', value: '${rows.length}'),
          OrderMetric(label: 'Open', value: '$open'),
          OrderMetric(label: 'Units pending', value: '$pending'),
        ],
      ),
    );
  }
}

class OrderMetric extends StatelessWidget {
  const OrderMetric({super.key, required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
      ),
      Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 10)),
    ],
  );
}

class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.order,
    required this.onReceive,
    required this.onDelete,
  });
  final Map<String, dynamic> order;
  final ValueChanged<Map<String, dynamic>> onReceive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final items = (order['items'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    final status = order['status']?.toString() ?? 'Open';
    final color = status == 'Received' ? AppColors.success : AppColors.accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Purchase order #${order['order_number']}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'delete', child: Text('Delete order')),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .12),
                    border: Border.all(color: color.withValues(alpha: .5)),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(color: color, fontSize: 10),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['product_name']?.toString() ?? 'Product',
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            '${item['quantity_received'] ?? 0} received of ${item['quantity_ordered'] ?? 0}',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if ((int.tryParse('${item['quantity_remaining']}') ?? 0) >
                        0)
                      IconButton(
                        tooltip: 'Receive order item',
                        onPressed: () => onReceive(item),
                        icon: const Icon(
                          Icons.move_to_inbox_outlined,
                          color: AppColors.accent,
                        ),
                      ),
                  ],
                ),
              ),
            if (order['notes'] != null && '${order['notes']}'.isNotEmpty)
              Text(
                '${order['notes']}',
                style: const TextStyle(color: AppColors.muted, fontSize: 11),
              ),
          ],
        ),
      ),
    );
  }
}
