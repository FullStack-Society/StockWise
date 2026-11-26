import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/workspace_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({
    super.key,
    required this.token,
    required this.organizationId,
  });
  final String token;
  final int organizationId;
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _api = WorkspaceApi(ApiClient());
  final _search = TextEditingController();
  String? _status;
  late Future<List<Map<String, dynamic>>> _items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _load() => _items = _api.inventory(
    widget.token,
    widget.organizationId,
    search: _search.text,
    stockStatus: _status,
  );

  Future<void> _addProduct() async {
    final name = TextEditingController();
    final sku = TextEditingController();
    final price = TextEditingController(text: '0');
    final quantity = TextEditingController(text: '0');
    final reorder = TextEditingController(text: '50');
    final form = GlobalKey<FormState>();
    final input = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add inventory item'),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _entry(name, 'Product name'),
                _entry(sku, 'SKU'),
                _entry(price, 'Unit price', numeric: true),
                _entry(quantity, 'Current quantity', numeric: true),
                _entry(reorder, 'Reorder point', numeric: true),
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
              if (!form.currentState!.validate()) return;
              Navigator.pop(context, {
                'product_name': name.text.trim(),
                'sku': sku.text.trim(),
                'price': double.parse(price.text),
                'quantity': int.parse(quantity.text),
                'reorder_point': int.parse(reorder.text),
                'category_id': null,
                'description': null,
                'upc': null,
                'variant': null,
              });
            },
            child: const Text('Save item'),
          ),
        ],
      ),
    );
    name.dispose();
    sku.dispose();
    price.dispose();
    quantity.dispose();
    reorder.dispose();
    if (input == null || !mounted) return;
    try {
      await _api.createProduct(widget.token, widget.organizationId, input);
      if (mounted) {
        setState(_load);
        _notice('Inventory item added.');
      }
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
    }
  }

  Future<void> _stocktake(Map<String, dynamic> product) async {
    final quantity = TextEditingController(text: '${product['quantity'] ?? 0}');
    final form = GlobalKey<FormState>();
    final counted = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Count ${product['product_name'] ?? 'item'}'),
        content: Form(
          key: form,
          child: TextFormField(
            controller: quantity,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Counted quantity'),
            validator: (value) =>
                int.tryParse(value ?? '') == null || int.parse(value!) < 0
                ? 'Enter a non-negative whole number.'
                : null,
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
            child: const Text('Save count'),
          ),
        ],
      ),
    );
    quantity.dispose();
    if (counted == null || !mounted) return;
    try {
      await _api.stocktake(
        widget.token,
        widget.organizationId,
        int.parse(product['product_id'].toString()),
        counted,
      );
      if (mounted) {
        setState(_load);
        _notice('Stock count saved.');
      }
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
    }
  }

  void _notice(String message, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? AppColors.danger : AppColors.success,
        ),
      );

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _items,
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
                      'Inventory',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Products and stock levels',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton.filled(
                onPressed: _addProduct,
                tooltip: 'Add inventory item',
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              children: [
                TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => setState(_load),
                  decoration: InputDecoration(
                    hintText: 'Search products or SKU',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      onPressed: () => setState(_load),
                      icon: const Icon(Icons.arrow_forward),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Stock status'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All stock')),
                    DropdownMenuItem(
                      value: 'In stock',
                      child: Text('In stock'),
                    ),
                    DropdownMenuItem(
                      value: 'Low stock',
                      child: Text('Low stock'),
                    ),
                    DropdownMenuItem(
                      value: 'Critical',
                      child: Text('Critical'),
                    ),
                  ],
                  onChanged: (value) => setState(() {
                    _status = value;
                    _load();
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (snapshot.hasError)
            _LoadError(
              message: snapshot.error.toString(),
              retry: () => setState(_load),
            ),
          if (snapshot.connectionState == ConnectionState.waiting)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (snapshot.hasData && snapshot.data!.isEmpty)
            const SectionCard(
              child: Text(
                'No inventory items match this search.',
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          for (final item in snapshot.data ?? const <Map<String, dynamic>>[])
            _ProductCard(product: item, onStocktake: () => _stocktake(item)),
        ],
      ),
    ),
  );
}

Widget _entry(
  TextEditingController controller,
  String label, {
  bool numeric = false,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: TextFormField(
    controller: controller,
    keyboardType: numeric
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    decoration: InputDecoration(labelText: label),
    validator: (value) {
      if (value == null || value.trim().isEmpty) return '$label is required.';
      if (numeric && num.tryParse(value) == null) {
        return 'Enter a valid number.';
      }
      if (label != 'Unit price' && numeric && int.tryParse(value) == null) {
        return 'Enter a whole number.';
      }
      if (label == 'Unit price' && (num.tryParse(value) ?? -1) < 0) {
        return 'Price cannot be negative.';
      }
      if (label != 'Unit price' && numeric && (int.tryParse(value) ?? -1) < 0) {
        return 'Value cannot be negative.';
      }
      return null;
    },
  ),
);

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onStocktake});
  final Map<String, dynamic> product;
  final VoidCallback onStocktake;
  @override
  Widget build(BuildContext context) {
    final quantity = int.tryParse('${product['quantity']}') ?? 0;
    final status = quantity <= 25
        ? 'Critical'
        : quantity <= 50
        ? 'Low stock'
        : 'In stock';
    final color = quantity <= 25
        ? AppColors.danger
        : quantity <= 50
        ? AppColors.accent
        : AppColors.success;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SectionCard(
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(color: AppColors.accentSoft),
              child: const Icon(
                Icons.inventory_2_outlined,
                color: AppColors.accent,
                size: 19,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product['product_name']?.toString() ?? 'Product',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${product['sku'] ?? ''} · $status',
                    style: TextStyle(color: color, fontSize: 11),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$quantity',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Text(
                  'units',
                  style: TextStyle(color: AppColors.muted, fontSize: 10),
                ),
              ],
            ),
            IconButton(
              tooltip: 'Record stock count',
              onPressed: onStocktake,
              icon: const Icon(Icons.tune, color: AppColors.accent),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.retry});
  final String message;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      children: [
        Text(message, style: const TextStyle(color: AppColors.danger)),
        TextButton.icon(
          onPressed: retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Retry'),
        ),
      ],
    ),
  );
}
