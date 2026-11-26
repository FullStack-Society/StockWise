import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/workspace_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({
    super.key,
    required this.token,
    required this.organizationId,
  });
  final String token;
  final int organizationId;
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _api = WorkspaceApi(ApiClient());
  int _days = 30;
  late Future<Map<String, dynamic>> _report;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() =>
      _report = _api.report(widget.token, widget.organizationId, _days);
  String _value(dynamic value) =>
      int.tryParse(value?.toString() ?? '')?.toString() ??
      (double.tryParse(value?.toString() ?? '')?.toStringAsFixed(2) ?? '0');

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _report,
    builder: (context, snapshot) => RefreshIndicator(
      onRefresh: () async => setState(_load),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Reports', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          const Text(
            'Inventory activity and value',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 30, label: Text('30 days')),
              ButtonSegment(value: 90, label: Text('90 days')),
              ButtonSegment(value: 365, label: Text('1 year')),
            ],
            selected: {_days},
            onSelectionChanged: (selection) => setState(() {
              _days = selection.first;
              _load();
            }),
          ),
          const SizedBox(height: 14),
          if (snapshot.hasError)
            SectionCard(
              child: Column(
                children: [
                  Text(
                    snapshot.error.toString(),
                    style: const TextStyle(color: AppColors.danger),
                  ),
                  TextButton(
                    onPressed: () => setState(_load),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          if (snapshot.connectionState == ConnectionState.waiting)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (snapshot.hasData) ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final width = (constraints.maxWidth - 10) / 2;
                final report = snapshot.data!;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _MetricCard(
                      width: width,
                      label: 'Products',
                      value: _value(report['product_count']),
                      icon: Icons.inventory_2_outlined,
                    ),
                    _MetricCard(
                      width: width,
                      label: 'Stock units',
                      value: _value(report['stock_units']),
                      icon: Icons.stacked_bar_chart,
                    ),
                    _MetricCard(
                      width: width,
                      label: 'Inventory value',
                      value: '₱${_value(report['inventory_value'])}',
                      icon: Icons.payments_outlined,
                    ),
                    _MetricCard(
                      width: width,
                      label: 'Low stock',
                      value: _value(report['low_stock_count']),
                      icon: Icons.warning_amber_outlined,
                      danger: true,
                    ),
                    _MetricCard(
                      width: width,
                      label: 'Units received',
                      value: _value(report['units_received']),
                      icon: Icons.south_west,
                    ),
                    _MetricCard(
                      width: width,
                      label: 'Units issued',
                      value: _value(report['units_issued']),
                      icon: Icons.north_east,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            _DailyMovement(report: snapshot.data!),
          ],
        ],
      ),
    ),
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    this.danger = false,
  });
  final double width;
  final String label, value;
  final IconData icon;
  final bool danger;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.accent, size: 18),
          const SizedBox(height: 12),
          Text(
            label,
            style: const TextStyle(color: AppColors.muted, fontSize: 10),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: danger ? AppColors.danger : AppColors.text,
            ),
          ),
        ],
      ),
    ),
  );
}

class _DailyMovement extends StatelessWidget {
  const _DailyMovement({required this.report});
  final Map<String, dynamic> report;
  @override
  Widget build(BuildContext context) {
    final days = report['daily_movement'] is List
        ? (report['daily_movement'] as List).whereType<Map>().toList()
        : const [];
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading('Daily movement'),
          const SizedBox(height: 8),
          if (days.isEmpty)
            const Text(
              'No movement recorded for this period.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          for (final row in days.take(10))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${row['day'] ?? ''}',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  Text(
                    '+${row['units_received'] ?? 0}',
                    style: const TextStyle(
                      color: AppColors.success,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    '−${row['units_issued'] ?? 0}',
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
