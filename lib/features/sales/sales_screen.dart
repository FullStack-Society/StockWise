import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/workspace_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({
    super.key,
    required this.token,
    required this.organizationId,
  });
  final String token;
  final int organizationId;
  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final _api = WorkspaceApi(ApiClient());
  late Future<List<Map<String, dynamic>>> _products;
  final Map<int, int> _cart = {};
  String _payment = 'cash';
  bool _checkingOut = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() =>
      _products = _api.inventory(widget.token, widget.organizationId);
  int _int(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;
  double _double(dynamic value) =>
      double.tryParse(value?.toString() ?? '') ?? 0;

  Future<void> _checkout() async {
    final items = _cart.entries
        .where((entry) => entry.value > 0)
        .map((entry) => {'product_id': entry.key, 'quantity': entry.value})
        .toList();
    if (items.isEmpty) return;
    setState(() => _checkingOut = true);
    try {
      final result = await _api.checkout(
        widget.token,
        widget.organizationId,
        _payment,
        items,
      );
      if (!mounted) return;
      final sold =
          result['items_sold'] ??
          items.fold<int>(0, (sum, item) => sum + item['quantity']!);
      setState(() {
        _cart.clear();
        _checkingOut = false;
        _load();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sale recorded · $sold items'),
          backgroundColor: AppColors.success,
        ),
      );
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _checkingOut = false);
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
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _products,
    builder: (context, snapshot) => RefreshIndicator(
      onRefresh: () async => setState(_load),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Sales', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          const Text(
            'Select products and record a checkout.',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeading('Current sale'),
                const SizedBox(height: 10),
                if (_cart.isEmpty)
                  const Text(
                    'Your sale is empty.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                for (final entry in _cart.entries) ...[
                  Builder(
                    builder: (context) {
                      Map<String, dynamic>? product;
                      for (final row
                          in snapshot.data ?? const <Map<String, dynamic>>[]) {
                        if (_int(row['product_id']) == entry.key) {
                          product = row;
                          break;
                        }
                      }
                      if (product == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                product['product_name']?.toString() ??
                                    'Product',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            Text(
                              '${entry.value} × ₱${_double(product['price']).toStringAsFixed(2)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => setState(() {
                                if (entry.value <= 1) {
                                  _cart.remove(entry.key);
                                } else {
                                  _cart[entry.key] = entry.value - 1;
                                }
                              }),
                              icon: const Icon(
                                Icons.remove_circle_outline,
                                color: AppColors.accent,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _payment,
                  decoration: const InputDecoration(
                    labelText: 'Payment method',
                  ),
                  items: const [
                    DropdownMenuItem(value: 'cash', child: Text('Cash')),
                    DropdownMenuItem(value: 'card', child: Text('Card')),
                    DropdownMenuItem(value: 'qr', child: Text('QR payment')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _payment = value);
                  },
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed:
                        _cart.isEmpty || _checkingOut || !snapshot.hasData
                        ? null
                        : _checkout,
                    icon: _checkingOut
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.point_of_sale, size: 17),
                    label: const Text('Complete sale'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const SectionHeading('Available products'),
          const SizedBox(height: 8),
          if (snapshot.hasError)
            SectionCard(
              child: Text(
                snapshot.error.toString(),
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
          if (snapshot.connectionState == ConnectionState.waiting)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            ),
          for (final product in snapshot.data ?? const <Map<String, dynamic>>[])
            if (_int(product['quantity']) > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SectionCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product['product_name']?.toString() ?? 'Product',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${product['sku'] ?? ''} · ${product['quantity']} in stock',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '₱${_double(product['price']).toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: 'Add to sale',
                        onPressed: () {
                          final id = _int(product['product_id']);
                          if ((_cart[id] ?? 0) >= _int(product['quantity'])) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Sale quantity cannot exceed available stock.',
                                ),
                              ),
                            );
                            return;
                          }
                          setState(() => _cart[id] = (_cart[id] ?? 0) + 1);
                        },
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    ),
  );
}
