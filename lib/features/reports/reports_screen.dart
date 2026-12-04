import 'package:flutter/services.dart' as services;
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/workspace_api.dart';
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
  final _api = WorkspaceApi(ApiClient());
  late Future<ReportBundle> _data;
  String _group = 'Day';
  int _zoom = 0;
  final int _days = 365;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _data = _fetch();
  }

  Future<ReportBundle> _fetch() async {
    // The inventory report is required. These other requests only enrich it,
    // so a preferences or categories failure must not hide the report itself.
    final report = await _api.report(
      widget.token,
      widget.organizationId,
      _days,
    );
    var categories = <Map<String, dynamic>>[];
    var orders = <Map<String, dynamic>>[];
    var settings = <String, dynamic>{};
    try {
      categories = await _api.categories(widget.token, widget.organizationId);
    } on ApiException {
      // Category names remain available from the report product rows.
    }
    try {
      orders = await _api.orders(widget.token, widget.organizationId);
    } on ApiException {
      // Purchase-order value falls back to zero if orders are unavailable.
    }
    try {
      settings = await _api.settings(widget.token);
    } on ApiException {
      // USD is the display fallback when account preferences are unavailable.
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
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Print report'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Reports & Analytics',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Text(
                'Last $_days days · ${DateTime.now().toLocal().toString().split(' ').first}',
              ),
              const Divider(),
              Text(
                'Inventory selling value  ${_money(r['inventory_value'], data.currency)}',
              ),
              Text(
                'Purchase order value  ${_money(data.purchaseOrderValue, data.currency)}',
              ),
              Text('Units in stock  ${r['stock_units'] ?? 0}'),
              Text(
                'Recorded sales revenue  ${_money(r['sales_revenue'], data.currency)}',
              ),
              Text(
                'Sales  ${r['sales_count'] ?? 0} · ${r['units_sold'] ?? 0} units sold',
              ),
              Text(
                'Low / critical  ${r['low_stock_count'] ?? 0} / ${r['critical_count'] ?? 0}',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ReportsPage(
    isStaff: widget.role == 'staff',
    data: _data,
    group: _group,
    zoom: _zoom,
    money: _money,
    onRefresh: () async => setState(_load),
    onPrint: _printPreview,
    onExport: _export,
    onGroupChanged: (value) => setState(() => _group = value),
    onZoomChanged: (value) => setState(() => _zoom = value),
  );
}
