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
        child: const CustomPaint(painter: _StockWiseMarkPainter()),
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

class _StockWiseMarkPainter extends CustomPainter {
  const _StockWiseMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 40, size.height / 40);

    final accent = Paint()..color = AppColors.accent;
    canvas.drawLine(const Offset(9, 30.5), const Offset(31, 30.5), accent);
    canvas.drawRect(const Rect.fromLTWH(9, 22, 5, 7), accent);
    canvas.drawRect(
      const Rect.fromLTWH(17.5, 17, 5, 12),
      Paint()..color = AppColors.accent.withValues(alpha: .72),
    );
    canvas.drawRect(
      const Rect.fromLTWH(26, 12, 5, 17),
      Paint()..color = AppColors.accent.withValues(alpha: .48),
    );

    final trend = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final line = Path()
      ..moveTo(9, 16)
      ..lineTo(16, 12)
      ..lineTo(21, 14)
      ..lineTo(31, 7);
    canvas.drawPath(line, trend);
    final arrow = Path()
      ..moveTo(27.5, 7)
      ..lineTo(31, 7)
      ..lineTo(31, 10.5);
    canvas.drawPath(arrow, trend);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StockWiseMarkPainter oldDelegate) => false;
}
