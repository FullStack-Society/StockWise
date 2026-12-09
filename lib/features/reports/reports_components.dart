import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';

part 'report_charts.dart';

class ReportBundle {
  const ReportBundle(
    this.report,
    this.categories,
    this.purchaseOrderValue,
    this.currency, {
    this.usageAnalytics,
    this.usageAnalyticsError,
  });
  final Map<String, dynamic> report;
  final List<Map<String, dynamic>> categories;
  final double purchaseOrderValue;
  final String currency;
  final Map<String, dynamic>? usageAnalytics;
  final String? usageAnalyticsError;
}

class UsageAnalyticsPanel extends StatelessWidget {
  const UsageAnalyticsPanel({super.key, required this.data});
  final ReportBundle data;

  static const _pageLabels = <String, String>{
    'dashboard': 'Dashboard',
    'inventory': 'Inventory',
    'orders': 'Orders',
    'reports': 'Reports',
    'settings': 'Settings',
    'users': 'Users',
  };

  @override
  Widget build(BuildContext context) {
    final summary = data.usageAnalytics;
    final pages = (summary?['by_page'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Anonymous App Usage',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 3),
          Text(
            summary == null
                ? 'Usage analytics for opted-in members'
                : 'Last ${summary['days'] ?? 30} days · opted-in members only',
            style: const TextStyle(color: AppColors.muted, fontSize: 10),
          ),
          const SizedBox(height: 10),
          if (data.usageAnalyticsError != null)
            Text(
              data.usageAnalyticsError!,
              style: const TextStyle(color: AppColors.danger, fontSize: 11),
            )
          else if (summary == null || pages.isEmpty)
            const Text(
              'No opted-in page visits have been collected yet. Members can enable analytics in Settings → Security & Privacy.',
              style: TextStyle(color: AppColors.muted, fontSize: 11),
            )
          else ...[
            Text(
              '${summary['total_views'] ?? 0} visits',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            for (final item in pages)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _pageLabels['${item['page']}'] ??
                            '${item['page'] ?? 'Other'}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    Text(
                      '${item['views'] ?? 0}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 8),
          const Text(
            'Counts are grouped by page, organization, and day. No person or inventory details are included.',
            style: TextStyle(color: AppColors.muted, fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class KpiGrid extends StatelessWidget {
  const KpiGrid({super.key, required this.data, required this.money});
  final ReportBundle data;
  final String Function(dynamic, String) money;
  @override
  Widget build(BuildContext context) {
    final r = data.report;
    final low = int.tryParse('${r['low_stock_count']}') ?? 0;
    final critical = int.tryParse('${r['critical_count']}') ?? 0;
    final tiles = <(String, String, String, bool)>[
      (
        'INVENTORY SELLING VALUE',
        money(r['inventory_value'], data.currency),
        'On-hand units × selling price',
        false,
      ),
      (
        'PURCHASE ORDER VALUE',
        money(data.purchaseOrderValue, data.currency),
        'Across all recorded orders',
        false,
      ),
      (
        'UNITS IN STOCK',
        '${r['stock_units'] ?? 0}',
        'Across all active products',
        false,
      ),
      (
        'RECORDED SALES REVENUE',
        money(r['sales_revenue'], data.currency),
        'Earlier sales are not included',
        false,
      ),
      (
        'SALES',
        '${r['sales_count'] ?? 0}',
        '${r['units_sold'] ?? 0} units sold',
        false,
      ),
      (
        'LOW / CRITICAL',
        '${low + critical}',
        '$low low · $critical critical',
        low + critical > 0,
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth > 650 ? 3 : 2;
        final width = (box.maxWidth - (columns - 1) * 8) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tile in tiles)
              SizedBox(
                width: width,
                child: SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              tile.$1,
                              maxLines: 2,
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.monetization_on_outlined,
                            size: 14,
                            color: AppColors.accent,
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Text(
                        tile.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: tile.$4 ? AppColors.danger : AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tile.$3,
                        maxLines: 2,
                        style: TextStyle(
                          color: tile.$4 ? AppColors.danger : AppColors.success,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class MovementPanel extends StatelessWidget {
  const MovementPanel({
    super.key,
    required this.report,
    required this.group,
    required this.zoom,
    required this.onGroupChanged,
    required this.onZoomChanged,
    required this.money,
  });
  final Map<String, dynamic> report;
  final String group;
  final int zoom;
  final ValueChanged<String> onGroupChanged;
  final ValueChanged<int> onZoomChanged;
  final String Function(double) money;
  @override
  Widget build(BuildContext context) {
    final points = _movementPoints(report, group);
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Stock Movement',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 3),
          Text(
            '${group == 'Year' ? 'Yearly totals' : '$group units received and issued, with estimated selling value'} · ${report['timezone'] ?? 'Asia/Manila'}',
            style: const TextStyle(color: AppColors.muted, fontSize: 10),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'Day', label: Text('Day')),
                      ButtonSegment(value: 'Week', label: Text('Week')),
                      ButtonSegment(value: 'Month', label: Text('Month')),
                      ButtonSegment(value: 'Year', label: Text('Year')),
                    ],
                    selected: {group},
                    onSelectionChanged: (s) => onGroupChanged(s.first),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Zoom out',
                onPressed: () => onZoomChanged(math.min(4, zoom + 1)),
                icon: const Icon(Icons.add, size: 17),
              ),
              Text(
                '${(100 / (1 << zoom)).round()}%',
                style: const TextStyle(fontSize: 9),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Zoom in',
                onPressed: () => onZoomChanged(math.max(0, zoom - 1)),
                icon: const Icon(Icons.remove, size: 17),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Reset zoom',
                onPressed: () => onZoomChanged(0),
                icon: const Icon(Icons.refresh, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: const [
              _Legend(color: AppColors.success, label: 'Received · units'),
              _Legend(color: AppColors.danger, label: 'Issued · units'),
              _Legend(color: AppColors.accent, label: 'Received selling value'),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 190,
            width: double.infinity,
            child: points.isEmpty
                ? const Center(
                    child: Text(
                      'No stock movements were recorded in this period.',
                      style: TextStyle(color: AppColors.muted, fontSize: 11),
                    ),
                  )
                : CustomPaint(painter: _MovementPainter(points, zoom)),
          ),
          const SizedBox(height: 4),
          Text(
            'Received selling value is estimated using each product’s current selling price. ${points.isNotEmpty ? money(points.last.receivedValue) : ''}',
            style: const TextStyle(color: AppColors.muted, fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class CategoryPanel extends StatelessWidget {
  const CategoryPanel({
    super.key,
    required this.report,
    required this.categories,
    required this.money,
  });
  final Map<String, dynamic> report;
  final List<Map<String, dynamic>> categories;
  final String Function(double) money;
  @override
  Widget build(BuildContext context) {
    final grouped = <String, double>{
      for (final category in categories)
        '${category['category_name'] ?? category['name'] ?? 'Uncategorized'}':
            0,
    };
    for (final p
        in (report['products'] as List? ?? const []).whereType<Map>()) {
      final name = '${p['category'] ?? p['category_name'] ?? 'Uncategorized'}';
      final quantity = _num(p['quantity']);
      grouped[name] = (grouped[name] ?? 0) + _num(p['price']) * quantity;
    }
    final valueTotal = grouped.values.fold<double>(0, (a, b) => a + b);
    final useUnits = valueTotal == 0;
    if (useUnits) {
      grouped.updateAll((key, _) => 0);
      for (final p
          in (report['products'] as List? ?? const []).whereType<Map>()) {
        final name =
            '${p['category'] ?? p['category_name'] ?? 'Uncategorized'}';
        grouped[name] = (grouped[name] ?? 0) + _num(p['quantity']);
      }
    }
    final entries = grouped.entries.toList();
    final total = entries.fold<double>(0, (a, e) => a + e.value);
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Inventory by Category',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          Text(
            useUnits ? 'Share by units' : 'Share by current inventory value',
            style: const TextStyle(color: AppColors.muted, fontSize: 10),
          ),
          const SizedBox(height: 10),
          if (entries.isEmpty)
            const Text(
              'No active inventory to summarize.',
              style: TextStyle(color: AppColors.muted, fontSize: 11),
            )
          else ...[
            Center(
              child: SizedBox(
                width: 148,
                height: 148,
                child: CustomPaint(
                  painter: _DonutPainter(entries.map((e) => e.value).toList()),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${entries.length}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                        Text(
                          total > 0 ? 'categories' : 'no stock',
                          style: const TextStyle(
                            fontSize: 9,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (total == 0)
              const Center(
                child: Text(
                  'Categories appear here as stock is assigned to them.',
                  style: TextStyle(color: AppColors.muted, fontSize: 9),
                ),
              ),
            const SizedBox(height: 8),
            for (var i = 0; i < entries.length; i++)
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _categoryColors[i % _categoryColors.length],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      entries[i].key,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10),
                    ),
                  ),
                  Text(
                    total > 0
                        ? '${entries[i].value / total * 100 > 0 ? (entries[i].value / total * 100).toStringAsFixed(0) : '0'}%'
                        : '0%',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    useUnits
                        ? '${entries[i].value.round()} units'
                        : money(entries[i].value),
                    style: const TextStyle(color: AppColors.muted, fontSize: 9),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class MostIssued extends StatelessWidget {
  const MostIssued({
    super.key,
    required this.report,
    required this.currency,
    required this.money,
  });
  final Map<String, dynamic> report;
  final String currency;
  final String Function(double) money;
  @override
  Widget build(BuildContext context) {
    final products = (report['products'] as List? ?? const [])
        .whereType<Map>()
        .where((p) => _num(p['units_issued']) > 0)
        .take(10)
        .toList();
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Most Issued Products',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 8),
          if (products.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text(
                  'No product issues were recorded in this period.',
                  style: TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ),
            ),
          for (final p in products)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          '${p['name'] ?? 'Product'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${p['units_issued'] ?? 0} issued',
                          textAlign: TextAlign.end,
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${p['quantity'] ?? 0} in stock · ${p['quantity'] == 0 ? 'Critical' : (_num(p['quantity']) <= 50 ? 'Low stock' : 'In stock')}',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 9,
                          ),
                        ),
                      ),
                      Text(
                        money(_num(p['price']) * _num(p['quantity'])),
                        style: const TextStyle(fontSize: 9),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class MonthFooter extends StatelessWidget {
  const MonthFooter({super.key, required this.report});
  final Map<String, dynamic> report;
  @override
  Widget build(BuildContext context) {
    final net =
        (_num(report['monthly_units_received']) -
                _num(report['monthly_units_issued']))
            .round();
    final stats = [
      (
        'TRANSACTIONS · THIS MONTH',
        '${report['monthly_transaction_count'] ?? 0}',
        Icons.receipt_long_outlined,
      ),
      (
        'UNITS RECEIVED · THIS MONTH',
        '${report['monthly_units_received'] ?? 0}',
        Icons.south_west,
      ),
      (
        'NET STOCK MOVEMENT · THIS MONTH',
        '${net > 0 ? '+' : ''}$net units',
        Icons.north_east,
      ),
    ];
    return Column(
      children: [
        for (final stat in stats)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: SectionCard(
              child: Row(
                children: [
                  Icon(stat.$3, size: 16, color: AppColors.muted),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stat.$1,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          stat.$2,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
