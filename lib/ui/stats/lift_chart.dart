import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/lift_stats.dart';
import '../../domain/strength_tools.dart';
import '../../theme.dart';

/// Estimated 1RM over time, with min and max labels in [unit].
class LiftChart extends StatelessWidget {
  const LiftChart({
    super.key,
    required this.entries,
    required this.unit,
    required this.color,
    required this.emptyMessage,
  });

  final List<LiftEntry> entries;
  final WeightUnit unit;
  final Color color;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (entries.length < 2) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Text(
            emptyMessage,
            textAlign: TextAlign.center,
            style: Chalk.caption,
          ),
        ),
      );
    }
    final values = [
      for (final entry in entries) unit.fromKg(entry.estimatedOneRepMax),
    ];
    final labelStyle = TextStyle(
      color: Chalk.muted,
      fontSize: 11,
      fontWeight: FontWeight.w700,
    );
    return SizedBox(
      height: 190,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 20, right: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatWeight(values.reduce(math.max)), style: labelStyle),
                Text(formatWeight(values.reduce(math.min)), style: labelStyle),
              ],
            ),
          ),
          Expanded(
            child: CustomPaint(
              painter: _LiftChartPainter(values: values, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiftChartPainter extends CustomPainter {
  const _LiftChartPainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    final range = math.max(maxValue - minValue, 1);
    final rect = Rect.fromLTWH(4, 8, size.width - 8, size.height - 28);
    final grid = Paint()
      ..color = Chalk.track
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = rect.top + rect.height * i / 3;
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), grid);
    }

    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(
          rect.left + rect.width * i / (values.length - 1),
          rect.bottom - rect.height * (values[i] - minValue) / range,
        ),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    final dot = Paint()..color = color;
    for (final point in points) {
      canvas.drawCircle(point, 4, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _LiftChartPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}
