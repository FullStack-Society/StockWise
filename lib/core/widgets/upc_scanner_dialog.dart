import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme/app_theme.dart';
import '../utils/upc.dart';

Future<String?> showUpcScannerDialog(BuildContext context) =>
    showDialog<String>(
      context: context,
      builder: (context) => const _UpcScannerDialog(),
    );

class _UpcScannerDialog extends StatefulWidget {
  const _UpcScannerDialog();

  @override
  State<_UpcScannerDialog> createState() => _UpcScannerDialogState();
}

class _UpcScannerDialogState extends State<_UpcScannerDialog> {
  late final MobileScannerController _controller;
  String? _message;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      formats: const [BarcodeFormat.upcA, BarcodeFormat.ean13],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_completed) return;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue;
      if (value == null) continue;
      final upc = normalizeScannedUpc(value);
      if (upc != null) {
        _completed = true;
        Navigator.of(context).pop(upc);
        return;
      }
    }
    setState(() => _message = 'No UPC-A barcode detected. Try again.');
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Scan UPC-A barcode'),
    content: SizedBox(
      width: 420,
      height: 360,
      child: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: MobileScanner(
                controller: _controller,
                onDetect: _onDetect,
                errorBuilder: (context, error) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Camera unavailable. Check camera permission and try again. ${error.errorCode.name}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.danger),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _message ?? 'Point the camera at a UPC-A barcode.',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ],
  );
}
