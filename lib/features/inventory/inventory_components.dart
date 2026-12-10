import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';

List<List<String>> parseCsvRecords(String input) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  final text = input.replaceFirst(RegExp(r'^\uFEFF'), '');
  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    if (char == '"') {
      if (quoted && i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = !quoted;
      }
    } else if (!quoted && char == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (!quoted && (char == '\r' || char == '\n')) {
      if (char == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString());
      if (row.any((v) => v.trim().isNotEmpty)) rows.add(row);
      row = <String>[];
      cell.clear();
    } else {
      cell.write(char);
    }
  }
  if (quoted)
    throw const FormatException('CSV has an unfinished quoted field.');
  row.add(cell.toString());
  if (row.any((v) => v.trim().isNotEmpty)) rows.add(row);
  return rows;
}

Widget inventoryEntryField(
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

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.selected,
    required this.onSelectionChanged,
    required this.onStocktake,
    required this.onEdit,
    required this.onAdjust,
    required this.onDelete,
  });
  final Map<String, dynamic> product;
  final bool selected;
  final VoidCallback onSelectionChanged;
  final VoidCallback onStocktake;
  final VoidCallback onEdit, onAdjust, onDelete;
  @override
  Widget build(BuildContext context) {
    final quantity = int.tryParse('${product['quantity']}') ?? 0;
    final reorderPoint = int.tryParse('${product['reorder_point']}') ?? 50;
    final status = quantity == 0
        ? 'Critical'
        : quantity <= reorderPoint
        ? 'Low stock'
        : 'In stock';
    final color = quantity == 0
        ? AppColors.danger
        : quantity <= reorderPoint
        ? AppColors.accent
        : AppColors.success;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SectionCard(
        child: Row(
          children: [
            Checkbox(
              value: selected,
              visualDensity: VisualDensity.compact,
              onChanged: (_) => onSelectionChanged(),
            ),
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
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'count') onStocktake();
                if (value == 'adjust') onAdjust();
                if (value == 'edit') onEdit();
                if (value == 'delete') onDelete();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'count',
                  child: Text('Record stock count'),
                ),
                PopupMenuItem(value: 'adjust', child: Text('Adjust stock')),
                PopupMenuItem(value: 'edit', child: Text('Edit product')),
                PopupMenuItem(value: 'delete', child: Text('Delete product')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class InventoryMetric extends StatelessWidget {
  const InventoryMetric({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Row(
      children: [
        Icon(icon, color: AppColors.accent, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: AppColors.muted, fontSize: 10),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class InventoryLoadError extends StatelessWidget {
  const InventoryLoadError({
    super.key,
    required this.message,
    required this.retry,
  });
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
