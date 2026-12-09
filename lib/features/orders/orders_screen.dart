import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/apis/inventory_api.dart';
import '../../core/network/apis/orders_api.dart';
import '../../core/preferences/app_preferences.dart';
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
  final _ordersApi = OrdersApi(ApiClient());
  final _inventoryApi = InventoryApi(ApiClient());
  late Future<List<Map<String, dynamic>>> _orders;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() =>
      _orders = _ordersApi.orders(widget.token, widget.organizationId);
  void _message(String text, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: error ? AppColors.danger : AppColors.success,
        ),
      );

  Future<void> _history() async {
    try {
      final rows = await _ordersApi.orderHistory(
        widget.token,
        widget.organizationId,
      );
      if (!mounted) return;
      final preferences = AppPreferencesScope.of(context);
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
                      '${preferences.formatDate(row['occurred_at'] ?? row['created_at'])} · ${row['notes'] ?? ''}',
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
      await _ordersApi.deleteOrder(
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

  Future<void> _create({Map<String, dynamic>? order}) async {
    final products = await _inventoryApi.inventory(
      widget.token,
      widget.organizationId,
    );
    if (!mounted) return;
    if (products.isEmpty) {
      _message('Add an inventory item before creating an order.', error: true);
      return;
    }
    final orderItems = (order?['items'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    final notes = TextEditingController(
      text: order?['notes']?.toString() ?? '',
    );
    final productIds = orderItems.isEmpty
        ? <int>[int.parse(products.first['product_id'].toString())]
        : orderItems
              .map((item) => int.parse(item['product_id'].toString()))
              .toList();
    final quantities = orderItems.isEmpty
        ? <TextEditingController>[TextEditingController(text: '1')]
        : orderItems
              .map(
                (item) => TextEditingController(
                  text: item['quantity_ordered'].toString(),
                ),
              )
              .toList();
    final prices = orderItems.isEmpty
        ? <TextEditingController>[
            TextEditingController(
              text: products.first['price']?.toString() ?? '0',
            ),
          ]
        : orderItems
              .map(
                (item) => TextEditingController(
                  text: item['unit_price']?.toString() ?? '0',
                ),
              )
              .toList();
    final form = GlobalKey<FormState>();
    final result = await showDialog<(List<Map<String, dynamic>>, String)?>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(
            order == null
                ? 'Create purchase order'
                : 'Edit order #${order['order_number']}',
          ),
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
                        for (var i = 0; i < productIds.length; i++) ...[
                          if (i > 0) const Divider(height: 18),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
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
                                          .where((p) {
                                            final id = int.parse(
                                              p['product_id'].toString(),
                                            );
                                            return id == productIds[i] ||
                                                !productIds
                                                    .where(
                                                      (value) =>
                                                          value !=
                                                          productIds[i],
                                                    )
                                                    .contains(id);
                                          })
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
                                        if (v != null) {
                                          final product = products.firstWhere(
                                            (p) =>
                                                int.parse(
                                                  p['product_id'].toString(),
                                                ) ==
                                                v,
                                          );
                                          update(() {
                                            productIds[i] = v;
                                            prices[i].text =
                                                product['price']?.toString() ??
                                                '0';
                                          });
                                        }
                                      },
                                    ),
                                  ),
                                  if (productIds.length > 1)
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => update(() {
                                        productIds.removeAt(i);
                                        quantities.removeAt(i).dispose();
                                        prices.removeAt(i).dispose();
                                      }),
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                      ),
                                    ),
                                ],
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: quantities[i],
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Quantity',
                                      ),
                                      validator: (v) {
                                        final quantity = int.tryParse(v ?? '');
                                        return quantity == null ||
                                                quantity < 1 ||
                                                quantity > 2147483647
                                            ? 'Enter 1+'
                                            : null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: prices[i],
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      decoration: const InputDecoration(
                                        labelText: 'Unit value',
                                      ),
                                      validator: (v) {
                                        final value = double.tryParse(v ?? '');
                                        return value == null ||
                                                !value.isFinite ||
                                                value < 0 ||
                                                value > 999999999999.99
                                            ? 'Enter a valid unit value'
                                            : null;
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed:
                                productIds.length >= products.length ||
                                    productIds.length >= 100
                                ? null
                                : () => update(() {
                                    final available = products.firstWhere(
                                      (product) => !productIds.contains(
                                        int.parse(
                                          product['product_id'].toString(),
                                        ),
                                      ),
                                    );
                                    productIds.add(
                                      int.parse(
                                        available['product_id'].toString(),
                                      ),
                                    );
                                    quantities.add(
                                      TextEditingController(text: '1'),
                                    );
                                    prices.add(
                                      TextEditingController(
                                        text:
                                            available['price']?.toString() ??
                                            '0',
                                      ),
                                    );
                                  }),
                            icon: const Icon(Icons.add),
                            label: const Text('Add product'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextField(
                    controller: notes,
                    maxLength: 1000,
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
                    items.add({
                      'product_id': productIds[i],
                      'quantity_ordered': int.parse(quantities[i].text),
                      'unit_price': double.parse(prices[i].text),
                    });
                  }
                  Navigator.pop(context, (items, notes.text));
                }
              },
              child: Text(order == null ? 'Create order' : 'Save changes'),
            ),
          ],
        ),
      ),
    );
    for (final controller in quantities) {
      controller.dispose();
    }
    for (final controller in prices) {
      controller.dispose();
    }
    notes.dispose();
    if (result == null || !mounted) return;
    try {
      if (order == null) {
        await _ordersApi.createOrder(
          widget.token,
          widget.organizationId,
          result.$1,
          result.$2,
        );
      } else {
        await _ordersApi.updateOrder(
          widget.token,
          widget.organizationId,
          int.parse(order['order_id'].toString()),
          result.$1,
          result.$2,
        );
      }
      if (mounted) {
        setState(_load);
        _message(order == null ? 'Purchase order created.' : 'Order updated.');
      }
    } on ApiException catch (error) {
      if (mounted) _message(error.message, error: true);
    }
  }

  Future<void> _editOrder(Map<String, dynamic> order) => _create(order: order);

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
      await _ordersApi.receiveOrderItem(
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
    onEdit: _editOrder,
    onReceive: _receive,
    onDelete: _deleteOrder,
  );
}
