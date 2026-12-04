import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/workspace_api.dart';
import '../../core/theme/app_theme.dart';
import 'sales_page.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({
    super.key,
    required this.token,
    required this.organizationId,
    required this.role,
  });
  final String token;
  final int organizationId;
  final String role;
  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final _api = WorkspaceApi(ApiClient());
  late Future<List<Map<String, dynamic>>> _products;
  late Future<String?> _merchantQr;
  late Future<List<Map<String, dynamic>>> _movements;
  final Map<int, int> _cart = {};
  String _payment = 'cash';
  String _search = '';
  bool _externalPaymentConfirmed = false;
  bool _checkingOut = false;
  @override
  void initState() {
    super.initState();
    _load();
    _merchantQr = _api.merchantQr(widget.token, widget.organizationId);
    _movements = _api.inventoryMovements(widget.token, widget.organizationId);
  }

  void _load() =>
      _products = _api.inventory(widget.token, widget.organizationId);
  int _int(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;

  Future<void> _configureQr() async {
    if (widget.role != 'owner' && widget.role != 'manager') return;
    try {
      final existingQr = await _merchantQr;
      if (!mounted) return;

      final controller = TextEditingController(text: existingQr ?? '');
      try {
        final value = await showDialog<String>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Merchant payment QR'),
            content: TextField(
              controller: controller,
              minLines: 3,
              maxLines: 7,
              decoration: const InputDecoration(
                labelText: 'Image data URL',
                hintText: 'data:image/png;base64,...',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, ''),
                child: const Text('Remove QR'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, controller.text.trim()),
                child: const Text('Save QR'),
              ),
            ],
          ),
        );
        if (value == null || !mounted) return;

        await _api.updateMerchantQr(
          widget.token,
          widget.organizationId,
          value.isEmpty ? null : value,
        );
        if (!mounted) return;
        setState(
          () => _merchantQr = _api.merchantQr(
            widget.token,
            widget.organizationId,
          ),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Merchant QR saved.'),
            backgroundColor: AppColors.success,
          ),
        );
      } finally {
        controller.dispose();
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
        _movements = _api.inventoryMovements(
          widget.token,
          widget.organizationId,
        );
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
  Widget build(BuildContext context) => SalesPage(
    products: _products,
    merchantQr: _merchantQr,
    movements: _movements,
    role: widget.role,
    cart: _cart,
    payment: _payment,
    search: _search,
    externalPaymentConfirmed: _externalPaymentConfirmed,
    checkingOut: _checkingOut,
    onRefresh: () async => setState(() {
      _load();
      _movements = _api.inventoryMovements(widget.token, widget.organizationId);
    }),
    onConfigureQr: _configureQr,
    onSearchChanged: (value) => setState(() => _search = value),
    onDecrease: (id) => setState(() {
      if ((_cart[id] ?? 0) <= 1) {
        _cart.remove(id);
      } else {
        _cart[id] = _cart[id]! - 1;
      }
    }),
    onPaymentChanged: (value) => setState(() {
      _payment = value;
      _externalPaymentConfirmed = false;
    }),
    onExternalPaymentConfirmed: (value) =>
        setState(() => _externalPaymentConfirmed = value),
    onCheckout: _checkout,
    onAddProduct: (product) {
      final id = _int(product['product_id']);
      if ((_cart[id] ?? 0) >= _int(product['quantity'])) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sale quantity cannot exceed available stock.'),
          ),
        );
        return;
      }
      setState(() => _cart[id] = (_cart[id] ?? 0) + 1);
    },
  );
}
