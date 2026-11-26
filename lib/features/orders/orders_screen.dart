import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/workspace_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({
    super.key,
    required this.token,
    required this.organizationId,
  });
  final String token;
  final int organizationId;
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _api = WorkspaceApi(ApiClient());
  late Future<List<Map<String, dynamic>>> _orders;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _orders = _api.orders(widget.token, widget.organizationId);
  void _message(String text, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: error ? AppColors.danger : AppColors.success,
        ),
      );

  Future<void> _create() async {
    final products = await _api.inventory(widget.token, widget.organizationId);
    if (!mounted) return;
    if (products.isEmpty) {
      _message('Add an inventory item before creating an order.', error: true);
      return;
    }
    final quantity = TextEditingController(text: '1');
    final notes = TextEditingController();
    var selected = products.first;
    final form = GlobalKey<FormState>();
    final result = await showDialog<(Map<String, dynamic>, int, String)?>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Create purchase order'),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<Map<String, dynamic>>(
                  initialValue: selected,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Product'),
                  items: products
                      .map(
                        (product) => DropdownMenuItem(
                          value: product,
                          child: Text(
                            '${product['product_name']} · ${product['sku']}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) update(() => selected = value);
                  },
                ),
                TextFormField(
                  controller: quantity,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Quantity to order',
                  ),
                  validator: (value) =>
                      int.tryParse(value ?? '') == null || int.parse(value!) < 1
                      ? 'Enter a positive whole number.'
                      : null,
                ),
                TextField(
                  controller: notes,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(context, (
                    selected,
                    int.parse(quantity.text),
                    notes.text,
                  ));
                }
              },
              child: const Text('Create order'),
            ),
          ],
        ),
      ),
    );
    quantity.dispose();
    notes.dispose();
    if (result == null || !mounted) return;
    try {
      await _api.createOrder(
        widget.token,
        widget.organizationId,
        int.parse(result.$1['product_id'].toString()),
        result.$2,
        double.tryParse(result.$1['price'].toString()) ?? 0,
        result.$3,
      );
      if (mounted) {
        setState(_load);
        _message('Purchase order created.');
      }
    } on ApiException catch (error) {
      if (mounted) _message(error.message, error: true);
    }
  }

  Future<void> _receive(
    Map<String, dynamic> order,
    Map<String, dynamic> item,
  ) async {
    final remaining = int.tryParse('${item['quantity_remaining']}') ?? 0;
    if (remaining <= 0) return;
    final quantity = TextEditingController(text: '$remaining');
    final form = GlobalKey<FormState>();
    final receive = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Receive order #${order['order_number']}'),
        content: Form(
          key: form,
          child: TextFormField(
            controller: quantity,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Quantity received (up to $remaining)',
            ),
            validator: (value) {
              final parsed = int.tryParse(value ?? '');
              return parsed == null || parsed < 1 || parsed > remaining
                  ? 'Enter a quantity from 1 to $remaining.'
                  : null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(context, int.parse(quantity.text));
              }
            },
            child: const Text('Receive stock'),
          ),
        ],
      ),
    );
    quantity.dispose();
    if (receive == null || !mounted) return;
    try {
      await _api.receiveOrderItem(
        widget.token,
        widget.organizationId,
        int.parse(order['order_id'].toString()),
        int.parse(item['item_id'].toString()),
        receive,
      );
      if (mounted) {
        setState(_load);
        _message('Received $receive units into inventory.');
      }
    } on ApiException catch (error) {
      if (mounted) _message(error.message, error: true);
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _orders,
    builder: (context, snapshot) => RefreshIndicator(
      onRefresh: () async => setState(_load),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Orders',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Purchase orders and receipts',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton.filled(
                onPressed: _create,
                tooltip: 'Create purchase order',
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (snapshot.hasError)
            SectionCard(
              child: Column(
                children: [
                  Text(
                    snapshot.error.toString(),
                    style: const TextStyle(color: AppColors.danger),
                  ),
                  TextButton(
                    onPressed: () => setState(_load),
                    child: const Text('Retry'),
                  ),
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
              child: Text(
                'No purchase orders yet.',
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          for (final order in snapshot.data ?? const <Map<String, dynamic>>[])
            _OrderCard(
              order: order,
              onReceive: (item) => _receive(order, item),
            ),
        ],
      ),
    ),
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onReceive});
  final Map<String, dynamic> order;
  final ValueChanged<Map<String, dynamic>> onReceive;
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
