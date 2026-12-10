import 'package:flutter/services.dart' as services;
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/network/api_client.dart';
import '../../core/network/apis/inventory_api.dart';
import '../../core/network/apis/orders_api.dart';
import '../../core/network/apis/reports_api.dart';
import '../../core/network/apis/settings_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/csv_files.dart';
import 'reports_components.dart';
import 'reports_page.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({
    super.key,
    required this.token,
    required this.organizationId,
    required this.role,
  });
  final String token;
  final int organizationId;
  final String role;
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _reportsApi = ReportsApi(ApiClient());
  final _inventoryApi = InventoryApi(ApiClient());
  final _ordersApi = OrdersApi(ApiClient());
  final _settingsApi = SettingsApi(ApiClient());
  late Future<ReportBundle> _data;
  String _group = 'Day';
  int _zoom = 0;
  int _days = 365;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _data = _fetch();
  }

  void _changePeriod(int days) {
    if (_days == days) return;
    setState(() {
      _days = days;
      _load();
    });
  }

  Future<ReportBundle> _fetch() async {
    // The inventory report is required. These other requests only enrich it,
    // so a preferences or categories failure must not hide the report itself.
    final report = await _reportsApi.report(
      widget.token,
      widget.organizationId,
      _days,
    );
    var categories = <Map<String, dynamic>>[];
    var orders = <Map<String, dynamic>>[];
    var settings = <String, dynamic>{};
    Map<String, dynamic>? usageAnalytics;
    String? usageAnalyticsError;
    try {
      categories = await _inventoryApi.categories(
        widget.token,
        widget.organizationId,
      );
    } on ApiException {
      // Category names remain available from the report product rows.
    }
    try {
      orders = await _ordersApi.orders(widget.token, widget.organizationId);
    } on ApiException {
      // Purchase-order value falls back to zero if orders are unavailable.
    }
    try {
      settings = await _settingsApi.settings(widget.token);
    } on ApiException {
      // USD is the display fallback when account preferences are unavailable.
    }
    if (widget.role != 'staff') {
      try {
        usageAnalytics = await _reportsApi.usageAnalytics(
          widget.token,
          widget.organizationId,
        );
      } on ApiException catch (error) {
        usageAnalyticsError = error.message;
      }
    }
    final purchaseValue = orders.fold<double>(0, (total, order) {
      final items = order['items'] as List? ?? const [];
      return total +
          items.whereType<Map>().fold<double>(0, (sum, item) {
            final qty =
                double.tryParse(
                  '${item['quantity_ordered'] ?? item['quantityOrdered'] ?? 0}',
                ) ??
                0;
            final price =
                double.tryParse(
                  '${item['unit_price'] ?? item['unitPrice'] ?? item['price'] ?? 0}',
                ) ??
                0;
            return sum + qty * price;
          });
    });
    return ReportBundle(
      report,
      categories,
      purchaseValue,
      settings['currency']?.toString() ?? 'USD',
      usageAnalytics: usageAnalytics,
      usageAnalyticsError: usageAnalyticsError,
    );
  }

  String _money(dynamic raw, String currency) {
    final amount = double.tryParse(raw?.toString() ?? '') ?? 0;
    final symbol = switch (currency) {
      'PHP' => '₱',
      'EUR' => '€',
      _ => r'$',
    };
    return '$symbol${amount.toStringAsFixed(2)}';
  }

  Future<void> _export(ReportBundle data) async {
    final report = data.report;
    String cell(Object? value) =>
        '"${(value ?? '').toString().replaceAll('"', '""')}"';
    final rows = <List<Object?>>[
      ['Inventory Report', 'Last $_days days'],
      ['Currency', data.currency],
      ['Period start', report['period_start']],
      ['Products', report['product_count']],
      ['Stock units', report['stock_units']],
      ['Inventory selling value', report['inventory_value']],
      ['Purchase order value', data.purchaseOrderValue],
      ['Sales', report['sales_count']],
      ['Units sold', report['units_sold']],
      ['Recorded sales revenue', report['sales_revenue']],
      ['Units received', report['units_received']],
      ['Units issued', report['units_issued']],
      ['Stock transactions', report['transaction_count']],
      [],
      ['Date', 'Units received', 'Units issued', 'Received stock value'],
      for (final row
          in (report['daily_movement'] as List? ?? const []).whereType<Map>())
        [
          row['day'],
          row['units_received'],
          row['units_issued'],
          row['received_value'],
        ],
      [],
      [
        'Product',
        'SKU',
        'Category',
        'Units issued',
        'Current stock',
        'Current stock value',
      ],
      for (final product
          in (report['products'] as List? ?? const []).whereType<Map>())
        [
          product['name'],
          product['sku'],
          product['category'],
          product['units_issued'],
          product['quantity'],
          (double.tryParse('${product['price']}') ?? 0) *
              (int.tryParse('${product['quantity']}') ?? 0),
        ],
    ];
    final csv = rows.map((row) => row.map(cell).join(',')).join('\r\n');
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Export CSV'),
        content: SizedBox(
          width: 520,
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
                  fileName: 'stockwise-inventory-report-${_days}d.csv',
                  contents: csv,
                );
                if (savedPath != null && context.mounted) {
                  Navigator.pop(context);
                  _message('Report CSV saved.');
                }
              } on Exception catch (error) {
                if (context.mounted) {
                  _message('Could not save report CSV: $error', error: true);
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
  }

  Future<void> _printPreview(ReportBundle data) async {
    final r = data.report;
    List<List<String>> tableRows(Iterable<Map> values, List<String> headers) =>
        [
          headers,
          for (final row in values)
            [for (final header in headers) '${row[header] ?? ''}'],
        ];

    pw.Widget pdfTable(List<List<String>> rows) => pw.Table(
      border: pw.TableBorder.all(width: .4, color: PdfColors.grey),
      children: [
        for (var index = 0; index < rows.length; index++)
          pw.TableRow(
            decoration: index == 0
                ? const pw.BoxDecoration(color: PdfColors.grey300)
                : null,
            children: [
              for (final value in rows[index])
                pw.Padding(
                  padding: const pw.EdgeInsets.all(4),
                  child: pw.Text(
                    value,
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: index == 0
                          ? pw.FontWeight.bold
                          : pw.FontWeight.normal,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );

    final dailyRows = (r['daily_movement'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final productRows = (r['products'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        build: (_) => [
          pw.Header(level: 0, text: 'Reports & Analytics'),
          pw.Text(
            'Last $_days days · ${DateTime.now().toLocal().toString().split(' ').first}',
          ),
          pw.SizedBox(height: 12),
          pw.Text('Key metrics', style: pw.TextStyle(fontSize: 14)),
          pw.SizedBox(height: 6),
          pdfTable([
            ['Metric', 'Value'],
            [
              'Inventory selling value',
              '${data.currency} ${r['inventory_value'] ?? 0}',
            ],
            [
              'Purchase order value',
              '${data.currency} ${data.purchaseOrderValue.toStringAsFixed(2)}',
            ],
            ['Units in stock', '${r['stock_units'] ?? 0}'],
            [
              'Recorded sales revenue',
              '${data.currency} ${r['sales_revenue'] ?? 0}',
            ],
            ['Sales', '${r['sales_count'] ?? 0}'],
            ['Units sold', '${r['units_sold'] ?? 0}'],
            ['Low stock', '${r['low_stock_count'] ?? 0}'],
            ['Critical stock', '${r['critical_count'] ?? 0}'],
          ]),
          pw.SizedBox(height: 14),
          pw.Text('Daily stock movement', style: pw.TextStyle(fontSize: 14)),
          pw.SizedBox(height: 6),
          pdfTable(
            tableRows(dailyRows, [
              'day',
              'units_received',
              'units_issued',
              'received_value',
            ]),
          ),
          pw.SizedBox(height: 14),
          pw.Text('Products', style: pw.TextStyle(fontSize: 14)),
          pw.SizedBox(height: 6),
          pdfTable(
            tableRows(productRows, [
              'name',
              'sku',
              'category',
              'units_issued',
              'quantity',
              'price',
            ]),
          ),
        ],
      ),
    );
    try {
      await Printing.layoutPdf(
        name: 'stockwise-inventory-report-${_days}d.pdf',
        onLayout: (_) => document.save(),
      );
    } on Exception catch (error) {
      if (mounted) _message('Could not print report: $error', error: true);
    }
  }

  void _message(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: error ? AppColors.danger : AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ReportsPage(
    isStaff: widget.role == 'staff',
    data: _data,
    periodDays: _days,
    group: _group,
    zoom: _zoom,
    money: _money,
    onRefresh: () async => setState(_load),
    onPrint: _printPreview,
    onExport: _export,
    onGroupChanged: (value) => setState(() => _group = value),
    onZoomChanged: (value) => setState(() => _zoom = value),
    onPeriodChanged: _changePeriod,
  );
}
