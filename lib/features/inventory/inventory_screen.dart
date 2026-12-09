import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' as services;

import '../../core/network/api_client.dart';
import '../../core/network/apis/inventory_api.dart';
import '../../core/network/apis/settings_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/csv_files.dart';
import '../../core/widgets/upc_scanner_dialog.dart';
import 'inventory_components.dart';
import 'inventory_page.dart';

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
  final _api = InventoryApi(ApiClient());
  final _settingsApi = SettingsApi(ApiClient());
  final _search = TextEditingController();
  String? _status;
  int? _categoryId;
  int _page = 1;
  final Set<int> _selectedProductIds = {};
  late Future<List<Map<String, dynamic>>> _items;
  late Future<List<Map<String, dynamic>>> _categories;

  @override
  void initState() {
    super.initState();
    _categories = _api.categories(widget.token, widget.organizationId);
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
    categoryId: _categoryId,
  );

  void _applyFilters() {
    setState(() {
      _page = 1;
      _selectedProductIds.clear();
      _load();
    });
  }

  void _toggleProductSelection(int productId) {
    setState(() {
      if (!_selectedProductIds.add(productId)) {
        _selectedProductIds.remove(productId);
      }
    });
  }

  void _togglePageSelection(List<int> productIds) {
    setState(() {
      if (productIds.every(_selectedProductIds.contains)) {
        _selectedProductIds.removeAll(productIds);
      } else {
        _selectedProductIds.addAll(productIds);
      }
    });
  }

  Future<void> _addProduct({Map<String, dynamic>? product}) async {
    List<Map<String, dynamic>> categories;
    try {
      categories = await _api.categories(widget.token, widget.organizationId);
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
      return;
    }
    final name = TextEditingController(
      text: '${product?['product_name'] ?? ''}',
    );
    final sku = TextEditingController(text: '${product?['sku'] ?? ''}');
    final price = TextEditingController(text: '${product?['price'] ?? 0}');
    final quantity = TextEditingController(
      text: '${product?['quantity'] ?? 0}',
    );
    final reorder = TextEditingController(
      text: '${product?['reorder_point'] ?? 50}',
    );
    final upc = TextEditingController(text: '${product?['upc'] ?? ''}');
    final description = TextEditingController(
      text: '${product?['description'] ?? ''}',
    );
    final variant = TextEditingController(text: '${product?['variant'] ?? ''}');
    int? categoryId = int.tryParse('${product?['category_id'] ?? ''}');
    final form = GlobalKey<FormState>();
    final input = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(
            product == null ? 'Add inventory item' : 'Edit inventory item',
          ),
          content: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  inventoryEntryField(name, 'Product name'),
                  inventoryEntryField(sku, 'SKU'),
                  inventoryEntryField(price, 'Unit price', numeric: true),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: upc,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'UPC-A (optional)',
                          ),
                          validator: (value) =>
                              value != null &&
                                  value.isNotEmpty &&
                                  !RegExp(r'^\d{12}$').hasMatch(value)
                              ? 'UPC-A must contain exactly 12 digits.'
                              : null,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Scan UPC-A',
                        onPressed: () async {
                          final scanned = await showUpcScannerDialog(context);
                          if (scanned != null && context.mounted) {
                            update(() => upc.text = scanned);
                          }
                        },
                        icon: const Icon(Icons.qr_code_scanner),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: categoryId,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('No category'),
                      ),
                      for (final category in categories)
                        DropdownMenuItem<int?>(
                          value: int.tryParse(
                            '${category['category_id'] ?? category['id']}',
                          ),
                          child: Text(
                            '${category['category_name'] ?? category['name'] ?? 'Category'}',
                          ),
                        ),
                    ],
                    onChanged: (value) => update(() => categoryId = value),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: variant,
                    decoration: const InputDecoration(
                      labelText: 'Variant (optional)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: description,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Description (optional)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  inventoryEntryField(
                    quantity,
                    'Current quantity',
                    numeric: true,
                  ),
                  inventoryEntryField(reorder, 'Reorder point', numeric: true),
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
                  'category_id': categoryId,
                  'description': description.text.trim().isEmpty
                      ? null
                      : description.text.trim(),
                  'upc': upc.text.trim().isEmpty ? null : upc.text.trim(),
                  'variant': variant.text.trim().isEmpty
                      ? null
                      : variant.text.trim(),
                });
              },
              child: Text(product == null ? 'Save item' : 'Save changes'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    sku.dispose();
    price.dispose();
    quantity.dispose();
    reorder.dispose();
    upc.dispose();
    description.dispose();
    variant.dispose();
    if (input == null || !mounted) return;
    try {
      if (product == null) {
        await _api.createProduct(widget.token, widget.organizationId, input);
      } else {
        await _api.updateProduct(
          widget.token,
          widget.organizationId,
          int.parse(product['product_id'].toString()),
          input,
        );
      }
      if (mounted) {
        setState(_load);
        _notice(
          product == null ? 'Inventory item added.' : 'Inventory item updated.',
        );
      }
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
    }
  }

  Future<void> _adjustStock(Map<String, dynamic> product) async {
    final quantity = TextEditingController(text: '1');
    final remarks = TextEditingController();
    var type = 'OUT';
    final form = GlobalKey<FormState>();
    final result = await showDialog<(String, int, String)?>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text('Adjust ${product['product_name']} stock'),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Movement'),
                  items: const [
                    DropdownMenuItem(value: 'OUT', child: Text('Issue stock')),
                    DropdownMenuItem(
                      value: 'ADJUST',
                      child: Text('Manual adjustment'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) update(() => type = value);
                  },
                ),
                TextFormField(
                  controller: quantity,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText: type == 'OUT'
                        ? 'Quantity to issue'
                        : 'Adjustment (+ or −)',
                  ),
                  validator: (value) {
                    final n = int.tryParse(value ?? '');
                    if (n == null || n == 0)
                      return 'Enter a non-zero whole number.';
                    if (type == 'OUT' && n < 0)
                      return 'Issue quantity must be positive.';
                    return null;
                  },
                ),
                TextFormField(
                  controller: remarks,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a reason.'
                      : null,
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
                if (form.currentState!.validate())
                  Navigator.pop(context, (
                    type,
                    int.parse(quantity.text),
                    remarks.text.trim(),
                  ));
              },
              child: const Text('Save movement'),
            ),
          ],
        ),
      ),
    );
    quantity.dispose();
    remarks.dispose();
    if (result == null || !mounted) return;
    try {
      await _api.adjustStock(
        widget.token,
        widget.organizationId,
        int.parse(product['product_id'].toString()),
        result.$1,
        result.$2,
        result.$3,
      );
      if (mounted) {
        setState(_load);
        _notice('Stock movement recorded.');
      }
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
    }
  }

  Future<void> _deleteProduct(Map<String, dynamic> product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete inventory item?'),
        content: Text(
          'Delete ${product['product_name']}? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final productId = int.parse(product['product_id'].toString());
    try {
      await _api.deleteProduct(widget.token, widget.organizationId, productId);
      if (mounted) {
        setState(() {
          _selectedProductIds.remove(productId);
          _page = 1;
          _load();
        });
        _notice('Inventory item deleted.');
      }
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
    }
  }

  Future<void> _deleteSelectedProducts() async {
    List<Map<String, dynamic>> products;
    try {
      products = await _items;
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
      return;
    }
    if (!mounted) return;
    final selected = products.where((product) {
      final id = int.tryParse('${product['product_id']}');
      return id != null && _selectedProductIds.contains(id);
    }).toList();
    if (selected.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete selected products?'),
        content: Text(
          'Delete ${selected.length} selected products? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Delete selected'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final deletedIds = <int>[];
    try {
      for (final product in selected) {
        final productId = int.parse(product['product_id'].toString());
        await _api.deleteProduct(
          widget.token,
          widget.organizationId,
          productId,
        );
        deletedIds.add(productId);
      }
      if (mounted) {
        setState(() {
          _selectedProductIds.clear();
          _page = 1;
          _load();
        });
        _notice(
          '${deletedIds.length} ${deletedIds.length == 1 ? 'product' : 'products'} deleted.',
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _selectedProductIds.removeAll(deletedIds);
          _load();
        });
        final message = deletedIds.isEmpty
            ? error.message
            : 'Deleted ${deletedIds.length} products before the next delete failed: ${error.message}';
        _notice(message, error: true);
      }
    }
  }

  Future<void> _showMovements() async {
    try {
      final movements = await _api.inventoryMovements(
        widget.token,
        widget.organizationId,
      );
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
                  'Inventory history',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (movements.isEmpty)
                  const Text('No stock movements recorded.'),
                for (final row in movements)
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: Text(
                      '${row['product_name'] ?? 'Product'} · ${row['transaction_type'] ?? 'Movement'}',
                    ),
                    subtitle: Text(
                      '${row['occurred_at'] ?? ''}\n${row['remarks'] ?? ''}',
                    ),
                    trailing: Text('${row['quantity'] ?? ''}'),
                    isThreeLine: true,
                  ),
              ],
            ),
          ),
        ),
      );
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
    }
  }

  Future<void> _manageCategories() async {
    final name = TextEditingController();
    try {
      var categories = await _api.categories(
        widget.token,
        widget.organizationId,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, update) => AlertDialog(
            title: const Text('Product categories'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: name,
                          decoration: const InputDecoration(
                            labelText: 'New category',
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () async {
                          if (name.text.trim().isEmpty) return;
                          try {
                            await _api.createCategory(
                              widget.token,
                              widget.organizationId,
                              name.text,
                            );
                            name.clear();
                            final updated = await _api.categories(
                              widget.token,
                              widget.organizationId,
                            );
                            update(() => categories = updated);
                          } on ApiException catch (e) {
                            if (mounted) _notice(e.message, error: true);
                          }
                        },
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (categories.isEmpty) const Text('No categories yet.'),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final category in categories)
                          ListTile(
                            title: Text(
                              '${category['category_name'] ?? category['name'] ?? 'Category'}',
                            ),
                            trailing: IconButton(
                              onPressed: () async {
                                final id = int.tryParse(
                                  '${category['category_id'] ?? category['id']}',
                                );
                                if (id == null) return;
                                try {
                                  await _api.deleteCategory(
                                    widget.token,
                                    widget.organizationId,
                                    id,
                                  );
                                  final updated = await _api.categories(
                                    widget.token,
                                    widget.organizationId,
                                  );
                                  update(() => categories = updated);
                                } on ApiException catch (e) {
                                  if (mounted) _notice(e.message, error: true);
                                }
                              },
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      );
      if (mounted) {
        setState(() {
          _categories = _api.categories(widget.token, widget.organizationId);
          _categoryId = null;
          _load();
        });
      }
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
    } finally {
      name.dispose();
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

  Future<void> _exportCsv() async {
    try {
      final products = await _api.inventory(
        widget.token,
        widget.organizationId,
      );
      if (!mounted) return;
      String cell(Object? value) =>
          '"${(value ?? '').toString().replaceAll('"', '""')}"';
      final rows = <List<Object?>>[
        [
          'Product Name',
          'SKU',
          'UPC-A',
          'Category',
          'Description',
          'Price',
          'Variant',
          'Quantity',
          'Reorder Point',
        ],
        ...products.map(
          (p) => [
            p['product_name'],
            p['sku'],
            p['upc'],
            p['category_name'],
            p['description'],
            p['price'],
            p['variant'],
            p['quantity'],
            p['reorder_point'],
          ],
        ),
      ];
      final csv = rows.map((row) => row.map(cell).join(',')).join('\r\n');
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Export inventory CSV'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(child: SelectableText(csv)),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await services.Clipboard.setData(
                  services.ClipboardData(text: csv),
                );
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Copy CSV'),
            ),
            FilledButton.icon(
              onPressed: () async {
                try {
                  final savedPath = await CsvFiles.saveCsv(
                    fileName: 'stockwise-inventory.csv',
                    contents: csv,
                  );
                  if (savedPath != null && context.mounted) {
                    Navigator.pop(context);
                    _notice('Inventory CSV saved.');
                  }
                } on Exception catch (error) {
                  if (context.mounted) {
                    _notice(
                      'Could not save inventory CSV: $error',
                      error: true,
                    );
                  }
                }
              },
              icon: const Icon(Icons.save_alt),
              label: const Text('Save CSV'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
    }
  }

  Future<void> _importCsv() async {
    final input = TextEditingController();
    final csv = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Import inventory CSV'),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            final selectedCsv = await CsvFiles.pickCsv();
                            if (selectedCsv != null && context.mounted) {
                              update(() => input.text = selectedCsv);
                            }
                          } on FormatException catch (error) {
                            if (context.mounted) {
                              _notice(error.message, error: true);
                            }
                          } on Exception catch (error) {
                            if (context.mounted) {
                              _notice(
                                'Could not open CSV: $error',
                                error: true,
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.upload_file),
                        label: const Text('Choose CSV file'),
                      ),
                      TextButton(
                        onPressed: () async {
                          try {
                            await CsvFiles.saveCsv(
                              fileName: 'stockwise-inventory-template.csv',
                              contents: 'Product Name,SKU,UPC-A,Category,Description,Price,Variant,Quantity,Reorder Point\r\n',
                            );
                          } on Exception catch (error) {
                            if (context.mounted) {
                              _notice(
                                'Could not save the CSV template: $error',
                                error: true,
                              );
                            }
                          }
                        },
                        child: const Text('Download template'),
                      ),
                    ],
                  ),
                ),
                TextField(
                  controller: input,
                  minLines: 8,
                  maxLines: 14,
                  decoration: const InputDecoration(
                    hintText: 'Or paste CSV with Product Name and SKU columns',
                    border: OutlineInputBorder(),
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
              onPressed: () => Navigator.pop(context, input.text),
              child: const Text('Import'),
            ),
          ],
        ),
      ),
    );
    input.dispose();
    if (csv == null || !mounted) return;
    try {
      final records = parseCsvRecords(csv);
      if (records.length < 2)
        throw const FormatException(
          'CSV needs a header and at least one product row.',
        );
      final headers = records.first
          .map((h) => h.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), ''))
          .toList();
      int column(List<String> aliases) => headers.indexWhere(aliases.contains);
      final nameCol = column(['name', 'productname']),
          skuCol = column(['sku', 'itemcode']);
      if (nameCol < 0 || skuCol < 0)
        throw const FormatException(
          'CSV must include Product Name and SKU columns.',
        );
      final categories = await _api.categories(
        widget.token,
        widget.organizationId,
      );
      final defaults = await _settingsApi.inventoryDefaults(widget.token);
      final defaultReorderPoint =
          int.tryParse('${defaults['default_reorder_point']}') ?? 50;
      final issues = <String>[];
      var imported = 0;
      for (var i = 1; i < records.length; i++) {
        final row = records[i];
        String value(List<String> keys, [String fallback = '']) {
          final index = column(keys);
          return index < 0 || index >= row.length
              ? fallback
              : row[index].trim();
        }

        final name = value(['name', 'productname']),
            sku = value(['sku', 'itemcode']);
        final price = num.tryParse(value(['price', 'unitprice'], '0'));
        final quantity = int.tryParse(
          value(['quantity', 'stock', 'currentstock'], '0'),
        );
        final reorder = int.tryParse(
          value([
            'reorderpoint',
            'reorderlevel',
            'minimumstock',
          ], '$defaultReorderPoint'),
        );
        final upc = value(['upc', 'upca', 'barcode', 'gtin12']);
        final categoryName = value(['category', 'categoryname']);
        final category = categories
            .where(
              (c) =>
                  '${c['category_name'] ?? c['name']}'.toLowerCase() ==
                  categoryName.toLowerCase(),
            )
            .firstOrNull;
        final errors = <String>[];
        if (name.isEmpty) errors.add('name is required');
        if (sku.isEmpty) errors.add('SKU is required');
        if (price == null || price < 0) errors.add('price is invalid');
        if (quantity == null || quantity < 0) errors.add('quantity is invalid');
        if (reorder == null || reorder < 0)
          errors.add('reorder point is invalid');
        if (upc.isNotEmpty && !RegExp(r'^\d{12}$').hasMatch(upc))
          errors.add('UPC-A must contain 12 digits');
        if (categoryName.isNotEmpty && category == null)
          errors.add('category was not found');
        if (errors.isNotEmpty) {
          issues.add('Row ${i + 1}: ${errors.join(', ')}');
          continue;
        }
        try {
          await _api.createProduct(widget.token, widget.organizationId, {
            'product_name': name,
            'sku': sku,
            'upc': upc.isEmpty ? null : upc,
            'category_id': category == null
                ? null
                : int.tryParse('${category['category_id'] ?? category['id']}'),
            'description': value(['description', 'details']).isEmpty
                ? null
                : value(['description', 'details']),
            'price': price,
            'variant': value(['variant', 'option']).isEmpty
                ? null
                : value(['variant', 'option']),
            'quantity': quantity,
            'reorder_point': reorder,
          });
          imported++;
        } on ApiException catch (error) {
          issues.add('Row ${i + 1}: ${error.message}');
        }
      }
      if (!mounted) return;
      setState(_load);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('CSV import complete'),
          content: SingleChildScrollView(
            child: Text(
              '$imported products imported.\n\n${issues.isEmpty ? 'No row errors.' : issues.join('\n')}',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } on FormatException catch (error) {
      if (mounted) _notice(error.message.toString(), error: true);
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
  Widget build(BuildContext context) => InventoryPage(
    items: _items,
    categories: _categories,
    searchController: _search,
    status: _status,
    categoryId: _categoryId,
    onRefresh: () async => setState(_load),
    onSearch: _applyFilters,
    onStatusChanged: (value) => setState(() {
      _status = value;
      _page = 1;
      _selectedProductIds.clear();
      _load();
    }),
    onCategoryChanged: (value) => setState(() {
      _categoryId = value;
      _page = 1;
      _selectedProductIds.clear();
      _load();
    }),
    onManageCategories: _manageCategories,
    onShowMovements: _showMovements,
    onExportCsv: _exportCsv,
    onImportCsv: _importCsv,
    onAddProduct: _addProduct,
    onStocktake: _stocktake,
    onEdit: (product) => _addProduct(product: product),
    onAdjust: _adjustStock,
    onDelete: _deleteProduct,
    onDeleteSelected: _deleteSelectedProducts,
    onTogglePageSelection: _togglePageSelection,
    onToggleProductSelection: _toggleProductSelection,
    page: _page,
    selectedProductIds: _selectedProductIds,
    onPageChanged: (page) => setState(() => _page = page),
  );
}
