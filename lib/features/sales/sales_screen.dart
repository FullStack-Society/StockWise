import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/apis/inventory_api.dart';
import '../../core/network/apis/sales_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/upc_scanner_dialog.dart';
import 'product_barcode_dialog.dart';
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
  final _inventoryApi = InventoryApi(ApiClient());
  final _salesApi = SalesApi(ApiClient());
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
    _merchantQr = _salesApi.merchantQr(widget.token, widget.organizationId);
    _movements = _inventoryApi.inventoryMovements(
      widget.token,
      widget.organizationId,
    );
  }

  void _load() =>
      _products = _inventoryApi.inventory(widget.token, widget.organizationId);
  int _int(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;

  Future<void> _scanProduct() async {
    final upc = await showUpcScannerDialog(context);
    if (upc == null || !mounted) return;

    try {
      final products = await _products;
      if (!mounted) return;
      Map<String, dynamic>? match;
      for (final product in products) {
        if (product['upc']?.toString() == upc) {
          match = product;
          break;
        }
      }
      if (match == null || _int(match['quantity']) < 1) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No in-stock product matches that UPC.'),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      }
      final id = _int(match['product_id']);
      if ((_cart[id] ?? 0) >= _int(match['quantity'])) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sale quantity cannot exceed available stock.'),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      }
      setState(() {
        _cart[id] = (_cart[id] ?? 0) + 1;
        _search = '';
      });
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

  Future<void> _configureQr() async {
    if (widget.role != 'owner' && widget.role != 'manager') return;
    try {
      final existingQr = await _merchantQr;
      if (!mounted) return;

      final controller = TextEditingController(text: existingQr ?? '');
      try {
        final value = await showDialog<String>(
          context: context,
          builder: (dialogContext) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              title: const Text('Merchant payment QR'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      FilePickerResult? result;
                      try {
                        result = await FilePicker.platform.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: const [
                            'jpg',
                            'jpeg',
                            'png',
                            'webp',
                          ],
                          withData: true,
                        );
                      } catch (error) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Could not open gallery: $error'),
                            ),
                          );
                        }
                        return;
                      }
                      if (!context.mounted || result == null) return;
                      final file = result.files.single;
                      final bytes = file.bytes;
                      if (bytes == null) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Could not read the selected image.'),
                            ),
                          );
                        }
                        return;
                      }
                      if (bytes.length > 1_500_000) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Choose an image smaller than 1.5 MB.',
                              ),
                            ),
                          );
                        }
                        return;
                      }
                      final extension = file.extension?.toLowerCase();
                      final mimeType = switch (extension) {
                        'jpg' || 'jpeg' => 'image/jpeg',
                        'png' => 'image/png',
                        'webp' => 'image/webp',
                        _ => null,
                      };
                      if (mimeType == null) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Choose a JPEG, PNG, or WebP image.',
                              ),
                            ),
                          );
                        }
                        return;
                      }
                      setDialogState(() {
                        controller.text =
                            'data:$mimeType;base64,${base64Encode(bytes)}';
                      });
                    },
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Choose from gallery'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: controller,
                    minLines: 3,
                    maxLines: 7,
                    decoration: const InputDecoration(
                      labelText: 'Image data URL',
                      hintText: 'data:image/png;base64,...',
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, ''),
                  child: const Text('Remove QR'),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, controller.text.trim()),
                  child: const Text('Save QR'),
                ),
              ],
            ),
          ),
        );
        if (value == null || !mounted) return;

        await _salesApi.updateMerchantQr(
          widget.token,
          widget.organizationId,
          value.isEmpty ? null : value,
        );
        if (!mounted) return;
        setState(
          () => _merchantQr = _salesApi.merchantQr(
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
      final result = await _salesApi.checkout(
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
        _movements = _inventoryApi.inventoryMovements(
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
      _movements = _inventoryApi.inventoryMovements(
        widget.token,
        widget.organizationId,
      );
    }),
    onConfigureQr: _configureQr,
    onScanProduct: _scanProduct,
    onShowBarcode: (product) => showProductBarcodeDialog(context, product),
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
