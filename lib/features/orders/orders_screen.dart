import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/workspace_api.dart';
import '../../core/theme/app_theme.dart';
import 'orders_page.dart';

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

  Future<void> _history() async {
    try {
      final rows = await _api.orderHistory(widget.token, widget.organizationId);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .75,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Order history',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                if (rows.isEmpty) const Text('No order history.'),
                for (final row in rows)
                  ListTile(
                    title: Text('${row['product_name'] ?? 'Product'}'),
                    subtitle: Text(
                      '${row['occurred_at'] ?? row['created_at'] ?? ''} · ${row['notes'] ?? ''}',
                    ),
                    trailing: Text(
                      '${row['quantity_received'] ?? row['quantity'] ?? ''}',
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) _message(e.message, error: true);
    }
  }

  Future<void> _deleteOrder(Map<String, dynamic> order) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete purchase order?'),
        content: Text('Delete purchase order #${order['order_number']}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _api.deleteOrder(
        widget.token,
        widget.organizationId,
        int.parse(order['order_id'].toString()),
      );
      if (mounted) {
        setState(_load);
        _message('Purchase order deleted.');
      }
    } on ApiException catch (e) {
      if (mounted) _message(e.message, error: true);
    }
  }

  Future<void> _create() async {
    final products = await _api.inventory(widget.token, widget.organizationId);
    if (!mounted) return;
    if (products.isEmpty) {
      _message('Add an inventory item before creating an order.', error: true);
      return;
    }
    final notes = TextEditingController();
    final productIds = <int>[
      int.parse(products.first['product_id'].toString()),
    ];
    final quantities = <TextEditingController>[
      TextEditingController(text: '1'),
    ];
    final form = GlobalKey<FormState>();
    final result = await showDialog<(List<Map<String, dynamic>>, String)?>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Create purchase order'),
          content: SizedBox(
            width: 520,
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (var i = 0; i < productIds.length; i++)
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  initialValue: productIds[i],
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                    labelText: 'Product ${i + 1}',
                                  ),
                                  items: products
                                      .map(
                                        (p) => DropdownMenuItem(
                                          value: int.parse(
                                            p['product_id'].toString(),
                                          ),
                                          child: Text(
                                            '${p['product_name']} · ${p['sku']}',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null)
                                      update(() => productIds[i] = v);
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 90,
                                child: TextFormField(
                                  controller: quantities[i],
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Qty',
                                  ),
                                  validator: (v) =>
                                      int.tryParse(v ?? '') == null ||
                                          int.parse(v!) < 1
                                      ? 'Enter 1+'
                                      : null,
                                ),
                              ),
                              if (productIds.length > 1)
                                IconButton(
                                  onPressed: () => update(() {
                                    productIds.removeAt(i);
                                    quantities.removeAt(i).dispose();
                                  }),
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                            ],
                          ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => update(() {
                              productIds.add(
                                int.parse(
                                  products.first['product_id'].toString(),
                                ),
                              );
                              quantities.add(TextEditingController(text: '1'));
                            }),
                            icon: const Icon(Icons.add),
                            label: const Text('Add another product'),
                          ),
                        ),
                      ],
                    ),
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
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  final items = <Map<String, dynamic>>[];
                  for (var i = 0; i < productIds.length; i++) {
                    final product = products.firstWhere(
                      (p) =>
                          int.parse(p['product_id'].toString()) ==
                          productIds[i],
                    );
                    items.add({
                      'product_id': productIds[i],
                      'quantity_ordered': int.parse(quantities[i].text),
                      'unit_price':
                          double.tryParse(product['price'].toString()) ?? 0,
                    });
                  }
                  Navigator.pop(context, (items, notes.text));
                }
              },
              child: const Text('Create order'),
            ),
          ],
        ),
      ),
    );
    for (final controller in quantities) {
      controller.dispose();
    }
    notes.dispose();
    if (result == null || !mounted) return;
    try {
      await _api.createOrder(
        widget.token,
        widget.organizationId,
        result.$1,
        result.$2,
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
  Widget build(BuildContext context) => OrdersPage(
    orders: _orders,
    onRefresh: () async => setState(_load),
    onCreate: _create,
    onHistory: _history,
    onReceive: _receive,
    onDelete: _deleteOrder,
  );
}
