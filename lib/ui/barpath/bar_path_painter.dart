import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/plate_tracker.dart';
import '../../domain/bar_path.dart';
import '../../theme.dart';

/// Draws the bar path, and optionally the plate the tracker follows, over a
/// camera preview or a video.
///
/// Positions come from frames of [sourceAspect] (width / height). The painted
/// area may have another aspect; both are taken to show the full height,
/// centred, like [BarPath.mappedTo].
class BarPathPainter extends CustomPainter {
  const BarPathPainter({
    required this.points,
    required this.sourceAspect,
    this.plate,
    this.plateLocked = false,
    this.mirror = false,
    this.upTo,
  });

  final List<BarPathPoint> points;
  final double sourceAspect;

  /// The followed (or candidate) plate, drawn as a ring.
  final PlateCircle? plate;
  final bool plateLocked;

  /// Front camera previews are mirrored.
  final bool mirror;

  /// Only points up to this time (for playback).
  final Duration? upTo;

  @override
  void paint(Canvas canvas, Size size) {
    final factor = sourceAspect / (size.width / size.height);
    Offset map(double x, double y) {
      var px = 0.5 + (x - 0.5) * factor;
      if (mirror) px = 1 - px;
      return Offset(px * size.width, y * size.height);
    }

    final scale = size.shortestSide / 400;
    final visible = upTo == null
        ? points
        : points.where((p) => p.time <= upTo!).toList();

    if (visible.isNotEmpty) {
      final start = map(visible.first.x, visible.first.y);
      _dashedVertical(canvas, start.dx, size.height, scale);

      final path = Path();
      for (var i = 0; i < visible.length; i++) {
        final point = map(visible[i].x, visible[i].y);
        final gap =
            i > 0 &&
            visible[i].time - visible[i - 1].time >
                const Duration(milliseconds: 300);
        if (i == 0 || gap) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7 * scale
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = Chalk.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5 * scale
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawCircle(start, 4.5 * scale, Paint()..color = Colors.white);
      final last = map(visible.last.x, visible.last.y);
      canvas.drawCircle(last, 6 * scale, Paint()..color = Chalk.accent);
      canvas.drawCircle(
        last,
        6 * scale,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * scale,
      );
    }

    final circle = plate;
    if (circle != null) {
      canvas.drawCircle(
        map(circle.x, circle.y),
        circle.radius * factor * size.width,
        Paint()
          ..color = plateLocked
              ? Chalk.accent
              : Colors.white.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (plateLocked ? 3 : 2) * scale,
      );
    }
  }

  /// A straight lift would follow this line.
  void _dashedVertical(Canvas canvas, double x, double height, double scale) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.6)
      ..strokeWidth = 1.5 * scale;
    final dash = 9 * scale;
    for (var y = 0.0; y < height; y += dash * 1.7) {
      canvas.drawLine(Offset(x, y), Offset(x, y + dash), paint);
    }
  }

  @override
  bool shouldRepaint(BarPathPainter oldDelegate) => true;
}

/// "6.2 cm" with the locale's decimal separator.
String formatCm(double value, String locale) =>
    '${NumberFormat('0.0', locale).format(value)} cm';

/// "1.84 m/s" with the locale's decimal separator.
String formatSpeed(double value, String locale) =>
    '${NumberFormat('0.00', locale).format(value)} m/s';
