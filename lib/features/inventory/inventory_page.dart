import 'package:material_ui/material_ui.dart';

import '../../core/preferences/app_preferences.dart';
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
    required this.onDeleteSelected,
    required this.onTogglePageSelection,
    required this.onToggleProductSelection,
    required this.page,
    required this.selectedProductIds,
    required this.onPageChanged,
  });

  static const _pageSize = 10;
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
  final VoidCallback onDeleteSelected;
  final ValueChanged<List<int>> onTogglePageSelection;
  final ValueChanged<int> onToggleProductSelection;
  final int page;
  final Set<int> selectedProductIds;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    final preferences = AppPreferencesScope.of(context);
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: items,
      builder: (context, snapshot) {
        final products = _orderedProducts(
          snapshot.data ?? const <Map<String, dynamic>>[],
          preferences.prioritizeLowStock,
        );
        final pageCount = products.isEmpty
            ? 1
            : (products.length + _pageSize - 1) ~/ _pageSize;
        final currentPage = page.clamp(1, pageCount).toInt();
        final start = (currentPage - 1) * _pageSize;
        final visibleProducts = products.skip(start).take(_pageSize).toList();
        final visibleIds = visibleProducts
            .map((item) => int.tryParse('${item['product_id']}'))
            .whereType<int>()
            .toList();
        final allVisibleSelected =
            visibleIds.isNotEmpty &&
            visibleIds.every(selectedProductIds.contains);

        return RefreshIndicator(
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
                  if (visibleIds.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => onTogglePageSelection(visibleIds),
                      icon: Icon(
                        allVisibleSelected
                            ? Icons.deselect_outlined
                            : Icons.select_all,
                      ),
                      label: Text(
                        allVisibleSelected ? 'Deselect page' : 'Select page',
                      ),
                    ),
                  if (selectedProductIds.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: onDeleteSelected,
                      icon: const Icon(Icons.delete_outline),
                      label: Text(
                        'Delete selected (${selectedProductIds.length})',
                      ),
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
                      decoration: const InputDecoration(
                        labelText: 'Stock status',
                      ),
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
              for (final item in visibleProducts)
                ProductCard(
                  product: item,
                  selected: selectedProductIds.contains(
                    int.tryParse('${item['product_id']}'),
                  ),
                  onSelectionChanged: () {
                    final id = int.tryParse('${item['product_id']}');
                    if (id != null) onToggleProductSelection(id);
                  },
                  onStocktake: () => onStocktake(item),
                  onEdit: () => onEdit(item),
                  onAdjust: () => onAdjust(item),
                  onDelete: () => onDelete(item),
                ),
              if (products.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    'Showing ${start + 1}-${start + visibleProducts.length} of ${products.length} items',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ),
              if (pageCount > 1)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Previous page',
                      onPressed: currentPage > 1
                          ? () => onPageChanged(currentPage - 1)
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text(
                      'Page $currentPage of $pageCount',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next page',
                      onPressed: currentPage < pageCount
                          ? () => onPageChanged(currentPage + 1)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              if (snapshot.hasData) ...[
                const SizedBox(height: 12),
                _summary(snapshot.data!, preferences),
              ],
            ],
          ),
        );
      },
    );
  }

  List<Map<String, dynamic>> _orderedProducts(
    List<Map<String, dynamic>> products,
    bool prioritizeLowStock,
  ) {
    if (!prioritizeLowStock) return products;
    final ordered = [...products];
    int rank(Map<String, dynamic> product) {
      final quantity = int.tryParse('${product['quantity'] ?? 0}') ?? 0;
      final reorder = int.tryParse('${product['reorder_point'] ?? 0}') ?? 0;
      if (quantity <= 0) return 0;
      if (quantity <= reorder) return 1;
      return 2;
    }

    ordered.sort((first, second) {
      final rankComparison = rank(first).compareTo(rank(second));
      if (rankComparison != 0) return rankComparison;
      final firstQuantity = int.tryParse('${first['quantity'] ?? 0}') ?? 0;
      final secondQuantity = int.tryParse('${second['quantity'] ?? 0}') ?? 0;
      return firstQuantity.compareTo(secondQuantity);
    });
    return ordered;
  }

  Widget _summary(
    List<Map<String, dynamic>> products,
    AppPreferences preferences,
  ) {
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
            value: preferences.formatMoney(value),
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
