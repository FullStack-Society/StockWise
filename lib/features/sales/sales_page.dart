import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/preferences/app_preferences.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';

/// Sales page layout. [SalesScreen] owns the cart and payment workflow.
class SalesPage extends StatelessWidget {
  const SalesPage({
    super.key,
    required this.products,
    required this.merchantQr,
    required this.movements,
    required this.role,
    required this.cart,
    required this.payment,
    required this.search,
    required this.externalPaymentConfirmed,
    required this.checkingOut,
    required this.onRefresh,
    required this.onConfigureQr,
    required this.onScanProduct,
    required this.onShowBarcode,
    required this.onSearchChanged,
    required this.onDecrease,
    required this.onPaymentChanged,
    required this.onExternalPaymentConfirmed,
    required this.onCheckout,
    required this.onAddProduct,
  });

  final Future<List<Map<String, dynamic>>> products;
  final Future<String?> merchantQr;
  final Future<List<Map<String, dynamic>>> movements;
  final String role;
  final Map<int, int> cart;
  final String payment;
  final String search;
  final bool externalPaymentConfirmed;
  final bool checkingOut;
  final Future<void> Function() onRefresh;
  final VoidCallback onConfigureQr;
  final VoidCallback onScanProduct;
  final ValueChanged<Map<String, dynamic>> onShowBarcode;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<int> onDecrease;
  final ValueChanged<String> onPaymentChanged;
  final ValueChanged<bool> onExternalPaymentConfirmed;
  final VoidCallback onCheckout;
  final ValueChanged<Map<String, dynamic>> onAddProduct;

  int salesInt(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;
  double salesDouble(dynamic value) =>
      double.tryParse(value?.toString() ?? '') ?? 0;
  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: products,
    builder: (context, snapshot) => RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Sales',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              if (role == 'owner' || role == 'manager')
                IconButton(
                  onPressed: onConfigureQr,
                  tooltip: 'Configure merchant QR',
                  icon: const Icon(Icons.qr_code_2),
                ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Select products and record a checkout.',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search product or SKU',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) =>
                      onSearchChanged(value.trim().toLowerCase()),
                ),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                tooltip: 'Scan UPC',
                onPressed: onScanProduct,
                icon: const Icon(Icons.qr_code_scanner),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeading('Current sale'),
                const SizedBox(height: 10),
                if (cart.isEmpty)
                  const Text(
                    'Your sale is empty.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                for (final entry in cart.entries) ...[
                  Builder(
                    builder: (context) {
                      Map<String, dynamic>? product;
                      for (final row
                          in snapshot.data ?? const <Map<String, dynamic>>[]) {
                        if (salesInt(row['product_id']) == entry.key) {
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
                              '${entry.value} × ${AppPreferencesScope.of(context).formatMoney(salesDouble(product['price']))}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => onDecrease(entry.key),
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
                Builder(
                  builder: (context) {
                    final total = cart.entries.fold<double>(0, (sum, entry) {
                      final found =
                          (snapshot.data ?? const <Map<String, dynamic>>[])
                              .where(
                                (p) => salesInt(p['product_id']) == entry.key,
                              );
                      final product = found.isEmpty ? null : found.first;
                      return sum +
                          (product == null
                              ? 0
                              : salesDouble(product['price']) * entry.value);
                    });
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            AppPreferencesScope.of(context).formatMoney(total),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: payment,
                  decoration: const InputDecoration(
                    labelText: 'Payment method',
                  ),
                  items: const [
                    DropdownMenuItem(value: 'cash', child: Text('Cash')),
                    DropdownMenuItem(value: 'card', child: Text('Card')),
                    DropdownMenuItem(value: 'qr', child: Text('QR payment')),
                  ],
                  onChanged: (value) {
                    if (value != null) onPaymentChanged(value);
                  },
                ),
                if (payment == 'qr') ...[
                  const SizedBox(height: 12),
                  FutureBuilder<String?>(
                    future: merchantQr,
                    builder: (context, qr) {
                      final imageData = qr.data;
                      if (qr.hasError)
                        return Text(
                          'Could not load payment QR: ${qr.error}',
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 12,
                          ),
                        );
                      if (qr.connectionState == ConnectionState.waiting)
                        return const Center(child: CircularProgressIndicator());
                      if (imageData == null || !imageData.contains(','))
                        return const Text(
                          'No organization payment QR has been configured.',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        );
                      try {
                        final bytes = base64Decode(
                          imageData.substring(imageData.indexOf(',') + 1),
                        );
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: 220,
                              maxHeight: 220,
                            ),
                            child: Image.memory(bytes, fit: BoxFit.contain),
                          ),
                        );
                      } catch (_) {
                        return const Text(
                          'The configured payment QR is invalid.',
                          style: TextStyle(color: AppColors.danger),
                        );
                      }
                    },
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: externalPaymentConfirmed,
                    onChanged: (v) => onExternalPaymentConfirmed(v ?? false),
                    title: const Text(
                      'I confirmed customer payment',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ],
                if (payment == 'card')
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: externalPaymentConfirmed,
                    onChanged: (v) => onExternalPaymentConfirmed(v ?? false),
                    title: const Text(
                      'I confirmed card payment',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed:
                        cart.isEmpty ||
                            checkingOut ||
                            !snapshot.hasData ||
                            ((payment == 'card' || payment == 'qr') &&
                                !externalPaymentConfirmed)
                        ? null
                        : onCheckout,
                    icon: checkingOut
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
            if (salesInt(product['quantity']) > 0 &&
                '${product['product_name'] ?? ''} ${product['sku'] ?? ''} ${product['upc'] ?? ''}'
                    .toLowerCase()
                    .contains(search))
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
                            const SizedBox(height: 4),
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
                        AppPreferencesScope.of(context)
                            .formatMoney(salesDouble(product['price'])),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if ((product['upc']?.toString() ?? '').isNotEmpty)
                        IconButton(
                          tooltip: 'Show UPC barcode',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => onShowBarcode(product),
                          icon: const Icon(Icons.barcode_reader),
                        ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: 'Add to sale',
                        onPressed: () {
                          final id = salesInt(product['product_id']);
                          if ((cart[id] ?? 0) >=
                              salesInt(product['quantity'])) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Sale quantity cannot exceed available stock.',
                                ),
                              ),
                            );
                            return;
                          }
                          onAddProduct(product);
                        },
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 14),
          const SectionHeading('Recently sold'),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: movements,
            builder: (context, history) {
              if (history.hasError) {
                return SectionCard(
                  child: Text(
                    '${history.error}',
                    style: const TextStyle(color: AppColors.danger),
                  ),
                );
              }
              if (history.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final sales = (history.data ?? const <Map<String, dynamic>>[])
                  .where(
                    (row) =>
                        row['transaction_type'] == 'OUT' &&
                        '${row['remarks'] ?? ''}'.startsWith('Sale '),
                  )
                  .take(10)
                  .toList();
              if (sales.isEmpty) {
                return const SectionCard(
                  child: Text(
                    'Completed sales will appear here.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                );
              }
              return SectionCard(
                child: Column(
                  children: [
                    for (final sale in sales)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('${sale['product_name'] ?? 'Product'}'),
                        subtitle: Text(
                          '${sale['remarks'] ?? ''} · ${AppPreferencesScope.of(context).formatDate(sale['created_at'])}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Text('−${sale['quantity'] ?? ''}'),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}
