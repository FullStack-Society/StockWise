import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';
import 'reports_components.dart';

/// Owns the Reports page layout; [ReportsScreen] supplies data and actions.
class ReportsPage extends StatelessWidget {
  const ReportsPage({
    super.key,
    required this.isStaff,
    required this.data,
    required this.periodDays,
    required this.group,
    required this.zoom,
    required this.money,
    required this.onRefresh,
    required this.onPrint,
    required this.onExport,
    required this.onGroupChanged,
    required this.onZoomChanged,
    required this.onPeriodChanged,
  });

  final bool isStaff;
  final Future<ReportBundle> data;
  final int periodDays;
  final String group;
  final int zoom;
  final String Function(dynamic, String) money;
  final Future<void> Function() onRefresh;
  final ValueChanged<ReportBundle> onPrint;
  final ValueChanged<ReportBundle> onExport;
  final ValueChanged<String> onGroupChanged;
  final ValueChanged<int> onZoomChanged;
  final ValueChanged<int> onPeriodChanged;

  @override
  Widget build(BuildContext context) {
    if (isStaff) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          Text(
            'Reports & Analytics',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 10),
          SectionCard(
            child: Text(
              'Reports are for Owners and Managers. Ask your organization owner to change your role if you need access.',
              style: TextStyle(color: AppColors.muted),
            ),
          ),
        ],
      );
    }

    return FutureBuilder<ReportBundle>(
      future: data,
      builder: (context, snapshot) => RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Reports & Analytics',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Sales, inventory value, purchase orders, and stock movement.',
                        style: TextStyle(color: AppColors.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: snapshot.hasData
                      ? () => onPrint(snapshot.data!)
                      : null,
                  tooltip: 'Print report',
                  icon: const Icon(Icons.print_outlined),
                ),
                IconButton(
                  onPressed: snapshot.hasData
                      ? () => onExport(snapshot.data!)
                      : null,
                  tooltip: 'Export CSV',
                  icon: const Icon(Icons.download_outlined),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: DropdownButton<int>(
                value: periodDays,
                onChanged: (value) {
                  if (value != null) onPeriodChanged(value);
                },
                items: const [
                  DropdownMenuItem(value: 30, child: Text('Last 30 days')),
                  DropdownMenuItem(value: 90, child: Text('Last 90 days')),
                  DropdownMenuItem(value: 365, child: Text('Last 365 days')),
                ],
              ),
            ),
            if (snapshot.hasError)
              SectionCard(
                child: Column(
                  children: [
                    Text(
                      '${snapshot.error}',
                      style: const TextStyle(color: AppColors.danger),
                    ),
                    TextButton(
                      onPressed: onRefresh,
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
              KpiGrid(data: snapshot.data!, money: money),
              const SizedBox(height: 12),
              MovementPanel(
                report: snapshot.data!.report,
                group: group,
                zoom: zoom,
                onGroupChanged: onGroupChanged,
                onZoomChanged: onZoomChanged,
                money: (value) => money(value, snapshot.data!.currency),
              ),
              const SizedBox(height: 12),
              CategoryPanel(
                report: snapshot.data!.report,
                categories: snapshot.data!.categories,
                money: (value) => money(value, snapshot.data!.currency),
              ),
              const SizedBox(height: 12),
              UsageAnalyticsPanel(data: snapshot.data!),
              const SizedBox(height: 12),
              MostIssued(
                report: snapshot.data!.report,
                currency: snapshot.data!.currency,
                money: (value) => money(value, snapshot.data!.currency),
              ),
              const SizedBox(height: 12),
              MonthFooter(report: snapshot.data!.report),
            ],
          ],
        ),
      ),
    );
  }
}
