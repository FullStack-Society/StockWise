part of 'reports_components.dart';

class _Point {
  const _Point(this.label, this.received, this.issued, this.receivedValue);
  final String label;
  final double received, issued, receivedValue;
}

List<_Point> _movementPoints(Map<String, dynamic> report, String group) {
  final buckets = <String, _Point>{};
  if (group == 'Year') {
    for (final row
        in (report['yearly_movement'] as List? ?? const []).whereType<Map>()) {
      final year = '${row['year'] ?? ''}';
      buckets[year] = _Point(
        year,
        _num(row['units_received']),
        _num(row['units_issued']),
        _num(row['received_value']),
      );
    }
  } else {
    for (final row
        in (report['daily_movement'] as List? ?? const []).whereType<Map>()) {
      final rawDate = '${row['day'] ?? ''}';
      final date = DateTime.tryParse(rawDate);
      if (date == null) continue;
      late DateTime keyDate;
      if (group == 'Week') {
        keyDate = date.subtract(Duration(days: date.weekday - 1));
      } else if (group == 'Month') {
        keyDate = DateTime(date.year, date.month);
      } else {
        keyDate = date;
      }
      final key = group == 'Month'
          ? '${keyDate.year}-${keyDate.month.toString().padLeft(2, '0')}'
          : keyDate.toIso8601String().substring(0, 10);
      final previous = buckets[key];
      buckets[key] = _Point(
        key,
        (previous?.received ?? 0) + _num(row['units_received']),
        (previous?.issued ?? 0) + _num(row['units_issued']),
        (previous?.receivedValue ?? 0) + _num(row['received_value']),
      );
    }
  }
  final ordered = buckets.values.toList()
    ..sort((a, b) => a.label.compareTo(b.label));
  return group == 'Day' && ordered.length > 31
      ? ordered.sublist(ordered.length - 31)
      : ordered;
}

double _num(dynamic value) => double.tryParse(value?.toString() ?? '') ?? 0;

class _MovementPainter extends CustomPainter {
  _MovementPainter(this.points, this.zoom);
  final List<_Point> points;
  final int zoom;
  @override
  void paint(Canvas canvas, Size size) {
    const left = 30.0, right = 8.0, top = 10.0, bottom = 24.0;
    final w = size.width - left - right, h = size.height - top - bottom;
    final maxUnits = math.max(
      1.0,
      points.fold<double>(
            0,
            (m, p) => math.max(m, math.max(p.received, p.issued)),
          ) *
          math.pow(1.8, zoom),
    );
    final maxValue = math.max(
      1.0,
      points.fold<double>(0, (m, p) => math.max(m, p.receivedValue)) *
          math.pow(1.8, zoom),
    );
    final grid = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = top + h * i / 3;
      canvas.drawLine(Offset(left, y), Offset(size.width - right, y), grid);
      final text = TextPainter(
        text: TextSpan(
          text: (maxUnits * (3 - i) / 3).round().toString(),
          style: const TextStyle(color: AppColors.muted, fontSize: 8),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, Offset(0, y - 5));
    }
    if (points.isEmpty) return;
    void draw(
      List<double> values,
      double max,
      Color color, {
      bool dashed = false,
    }) {
      final path = Path();
      for (var i = 0; i < values.length; i++) {
        final x =
            left + (points.length == 1 ? w / 2 : i * w / (points.length - 1));
        final y = top + h - values[i] / max * h;
        if (i == 0)
          path.moveTo(x, y);
        else
          path.lineTo(x, y);
      }
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      if (!dashed)
        canvas.drawPath(path, paint);
      else {
        for (var i = 0; i < points.length - 1; i++) {
          if (i.isOdd) continue;
          final x1 =
              left + (points.length == 1 ? w / 2 : i * w / (points.length - 1));
          final x2 =
              left +
              (points.length == 1 ? w / 2 : (i + 1) * w / (points.length - 1));
          final y1 = top + h - values[i] / max * h,
              y2 = top + h - values[i + 1] / max * h;
          canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint);
        }
      }
      final dot = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      for (var i = 0; i < values.length; i++) {
        final x =
            left + (points.length == 1 ? w / 2 : i * w / (points.length - 1));
        final y = top + h - values[i] / max * h;
        canvas.drawCircle(Offset(x, y), 2.4, dot);
      }
    }

    draw(points.map((p) => p.received).toList(), maxUnits, AppColors.success);
    draw(
      points.map((p) => p.issued).toList(),
      maxUnits,
      AppColors.danger,
      dashed: true,
    );
    draw(
      points.map((p) => p.receivedValue).toList(),
      maxValue,
      AppColors.accent,
    );
    final step = math.max(1, (points.length / 5).ceil());
    for (var i = 0; i < points.length; i += step) {
      final label = TextPainter(
        text: TextSpan(
          text: points[i].label.substring(
            0,
            math.min(7, points[i].label.length),
          ),
          style: const TextStyle(color: AppColors.muted, fontSize: 7),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x =
          left + (points.length == 1 ? w / 2 : i * w / (points.length - 1));
      label.paint(canvas, Offset(x - label.width / 2, top + h + 5));
    }
  }

  @override
  bool shouldRepaint(covariant _MovementPainter old) =>
      old.points != points || old.zoom != zoom;
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 8)),
    ],
  );
}

const _categoryColors = [
  Color(0xFFE99540),
  Color(0xFF3FB97A),
  Color(0xFF65A7DC),
  Color(0xFFBB83DA),
  Color(0xFFDC6E6E),
  Color(0xFFD6BD53),
];

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.values);
  final List<double> values;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(6, 6, size.width - 12, size.height - 12);
    final track = Paint()
      ..color = AppColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 15;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    final total = values.fold<double>(0, (a, b) => a + b);
    if (total == 0) return;
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = math.pi * 2 * values[i] / total;
      final paint = Paint()
        ..color = _categoryColors[i % _categoryColors.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = 15;
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.values != values;
}
