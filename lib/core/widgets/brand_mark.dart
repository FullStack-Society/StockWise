import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.panel,
          border: Border.all(color: AppColors.accent),
          borderRadius: BorderRadius.circular(7),
        ),
        child: const Icon(Icons.query_stats, color: AppColors.accent, size: 22),
      ),
      if (!compact) ...[
        const SizedBox(width: 10),
        const Text(
          'StockWise',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ],
    ],
  );
}
