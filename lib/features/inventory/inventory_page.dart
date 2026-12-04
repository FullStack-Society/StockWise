import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';
import 'inventory_components.dart';

class InventoryPage extends StatelessWidget {
  const InventoryPage({
    super.key,
    required this.items,
    required this.categories,
    required this.searchController,
    required this.status,
    required this.categoryId,
    required this.onRefresh,
    required this.onSearch,
    required this.onStatusChanged,
    required this.onCategoryChanged,
    required this.onManageCategories,
    required this.onShowMovements,
    required this.onExportCsv,
    required this.onImportCsv,
    required this.onAddProduct,
    required this.onStocktake,
    required this.onEdit,
    required this.onAdjust,
    required this.onDelete,
  });

  final Future<List<Map<String, dynamic>>> items;
  final Future<List<Map<String, dynamic>>> categories;
  final TextEditingController searchController;
  final String? status;
  final int? categoryId;
  final Future<void> Function() onRefresh;
  final VoidCallback onSearch;
  final ValueChanged<String?> onStatusChanged;
  final ValueChanged<int?> onCategoryChanged;
  final VoidCallback onManageCategories;
  final VoidCallback onShowMovements;
  final VoidCallback onExportCsv;
  final VoidCallback onImportCsv;
  final VoidCallback onAddProduct;
  final ValueChanged<Map<String, dynamic>> onStocktake;
  final ValueChanged<Map<String, dynamic>> onEdit;
  final ValueChanged<Map<String, dynamic>> onAdjust;
  final ValueChanged<Map<String, dynamic>> onDelete;

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: items,
    builder: (context, snapshot) => RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Inventory',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              const Text(
                'Manage current on-hand quantities across your business.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: onManageCategories,
                icon: const Icon(Icons.category_outlined),
                label: const Text('Categories'),
              ),
              OutlinedButton.icon(
                onPressed: onShowMovements,
                icon: const Icon(Icons.history),
                label: const Text('Stock history'),
              ),
              OutlinedButton.icon(
                onPressed: onExportCsv,
                icon: const Icon(Icons.download_outlined),
                label: const Text('Export CSV'),
              ),
              OutlinedButton.icon(
                onPressed: onImportCsv,
                icon: const Icon(Icons.upload_file_outlined),
                label: const Text('Import data'),
              ),
              FilledButton.icon(
                onPressed: onAddProduct,
                icon: const Icon(Icons.add),
                label: const Text('Add product'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              children: [
                TextField(
                  controller: searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => onSearch(),
                  decoration: InputDecoration(
                    hintText: 'Search products or SKU',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      onPressed: onSearch,
                      icon: const Icon(Icons.arrow_forward),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: status,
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
                  onChanged: onStatusChanged,
                ),
                const SizedBox(height: 8),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: categories,
                  builder: (context, categorySnapshot) =>
                      DropdownButtonFormField<int?>(
                        key: ValueKey(categoryId),
                        initialValue: categoryId,
                        decoration: const InputDecoration(
                          labelText: 'Category filter',
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('All categories'),
                          ),
                          for (final category
                              in categorySnapshot.data ??
                                  const <Map<String, dynamic>>[])
                            DropdownMenuItem<int?>(
                              value: int.tryParse(
                                '${category['category_id'] ?? category['id']}',
                              ),
                              child: Text(
                                '${category['category_name'] ?? category['name'] ?? 'Category'}',
                              ),
                            ),
                        ],
                        onChanged: onCategoryChanged,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (snapshot.hasError)
            InventoryLoadError(
              message: snapshot.error.toString(),
              retry: onSearch,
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
            ProductCard(
              product: item,
              onStocktake: () => onStocktake(item),
              onEdit: () => onEdit(item),
              onAdjust: () => onAdjust(item),
              onDelete: () => onDelete(item),
            ),
          if (snapshot.hasData) ...[
            const SizedBox(height: 12),
            _summary(snapshot.data!),
          ],
        ],
      ),
    ),
  );

  Widget _summary(List<Map<String, dynamic>> products) {
    final value = products.fold<double>(
      0,
      (sum, item) =>
          sum +
          (double.tryParse('${item['price'] ?? 0}') ?? 0) *
              (int.tryParse('${item['quantity'] ?? 0}') ?? 0),
    );
    final needsRestock = products.where((item) {
      final quantity = int.tryParse('${item['quantity'] ?? 0}') ?? 0;
      final reorder = int.tryParse('${item['reorder_point'] ?? 50}') ?? 50;
      return quantity <= reorder;
    }).length;
    return Row(
      children: [
        Expanded(
          child: InventoryMetric(
            label: 'Inventory value',
            value: '₱${value.toStringAsFixed(2)}',
            icon: Icons.attach_money,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: InventoryMetric(
            label: 'Needs restock',
            value: '$needsRestock',
            icon: Icons.warning_amber_outlined,
          ),
        ),
      ],
    );
  }
}
