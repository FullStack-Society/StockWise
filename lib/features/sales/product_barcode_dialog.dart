import 'package:barcode_widget/barcode_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/upc.dart';

Future<void> showProductBarcodeDialog(
  BuildContext context,
  Map<String, dynamic> product,
) async {
  final upc = product['upc']?.toString() ?? '';
  if (!isValidUpcA(upc)) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('This product does not have a valid UPC-A barcode.'),
        backgroundColor: AppColors.danger,
      ),
    );
    return;
  }

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(product['product_name']?.toString() ?? 'Product barcode'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BarcodeWidget(
            barcode: Barcode.upcA(),
            data: upc,
            width: 280,
            height: 105,
            backgroundColor: Colors.white,
            errorBuilder: (_, __) => const Text(
              'This UPC-A barcode could not be generated.',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
          const SizedBox(height: 8),
          SelectableText(upc),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Done'),
        ),
        FilledButton.icon(
          onPressed: () async {
            final document = pw.Document();
            document.addPage(
              pw.Page(
                build: (_) => pw.Center(
                  child: pw.Column(
                    mainAxisSize: pw.MainAxisSize.min,
                    children: [
                      pw.Text(
                        product['product_name']?.toString() ?? 'Product',
                        style: pw.TextStyle(
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 16),
                      pw.BarcodeWidget(
                        barcode: pw.Barcode.upcA(),
                        data: upc,
                        width: 340,
                        height: 120,
                      ),
                      pw.SizedBox(height: 8),
                      pw.Text(upc),
                    ],
                  ),
                ),
              ),
            );
            try {
              await Printing.layoutPdf(
                name: 'stockwise-upc-$upc.pdf',
                onLayout: (_) => document.save(),
              );
            } on Exception catch (error) {
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(
                    content: Text('Could not print barcode: $error'),
                    backgroundColor: AppColors.danger,
                  ),
                );
              }
            }
          },
          icon: const Icon(Icons.print_outlined),
          label: const Text('Print label'),
        ),
      ],
    ),
  );
}
