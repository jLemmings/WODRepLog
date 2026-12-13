/// The path of a barbell filmed from the side: where the plate centre (the end
/// of the bar) was over time.
///
/// Positions are normalized to the upright camera frame: x from 0 (left edge)
/// to 1 (right edge), y from 0 (top) to 1 (bottom).
library;

import 'dart:math' as math;

/// Diameter of a standard bumper plate. Every plate in competition and most in
/// gyms has it, which turns the plate seen on camera into a ruler.
const double standardPlateDiameterCm = 45;

class BarPathPoint {
  const BarPathPoint({required this.time, required this.x, required this.y});

  /// Time since the recording started.
  final Duration time;
  final double x;
  final double y;

  Map<String, Object> toJson() => {'t': time.inMilliseconds, 'x': x, 'y': y};
}

/// Numbers that describe how straight the bar moved.
class BarPathStats {
  const BarPathStats({
    required this.horizontalRangeCm,
    required this.maxLeftCm,
    required this.maxRightCm,
    required this.verticalTravelCm,
    required this.peakSpeedMetersPerSecond,
  });

  /// Distance between the leftmost and rightmost bar position.
  final double horizontalRangeCm;

  /// How far the bar went left / right of where it started.
  final double maxLeftCm;
  final double maxRightCm;

  /// Distance between the lowest and highest bar position.
  final double verticalTravelCm;

  /// Fastest upward bar speed.
  final double peakSpeedMetersPerSecond;
}

class BarPath {
  const BarPath({
    required this.points,
    required this.plateRadius,
    required this.frameAspect,
  });

  static const empty = BarPath(points: [], plateRadius: 0, frameAspect: 1);

  final List<BarPathPoint> points;

  /// Radius of the tracked plate as a fraction of the frame width.
  final double plateRadius;

  /// Width / height of the upright frame the points refer to.
  final double frameAspect;

  bool get isEmpty => points.length < 2 || plateRadius <= 0;

  double get _cmPerFrameWidth => standardPlateDiameterCm / (2 * plateRadius);

  /// Converts a horizontal distance (fraction of the width) to centimetres.
  double horizontalCm(double dx) => dx * _cmPerFrameWidth;

  /// Converts a vertical distance (fraction of the height) to centimetres.
  double verticalCm(double dy) => dy / frameAspect * _cmPerFrameWidth;

  /// Null when too little was tracked to measure anything.
  BarPathStats? get stats {
    if (isEmpty) return null;
    final start = points.first;
    var minX = start.x, maxX = start.x, minY = start.y, maxY = start.y;
    for (final point in points) {
      minX = math.min(minX, point.x);
      maxX = math.max(maxX, point.x);
      minY = math.min(minY, point.y);
      maxY = math.max(maxY, point.y);
    }
    return BarPathStats(
      horizontalRangeCm: horizontalCm(maxX - minX),
      maxLeftCm: horizontalCm(start.x - minX),
      maxRightCm: horizontalCm(maxX - start.x),
      verticalTravelCm: verticalCm(maxY - minY),
      peakSpeedMetersPerSecond: _peakUpwardSpeed(),
    );
  }

  /// Upward speed over windows of at least 150 ms, which irons out the
  /// frame-to-frame jitter of the tracker.
  double _peakUpwardSpeed() {
    const window = Duration(milliseconds: 150);
    var peak = 0.0;
    var j = 0;
    for (var i = 0; i < points.length; i++) {
      if (j < i) j = i;
      while (j < points.length && points[j].time - points[i].time < window) {
        j++;
      }
      if (j >= points.length) break;
      final seconds =
          (points[j].time - points[i].time).inMicroseconds / 1000000;
      // y grows downwards, so moving up makes y smaller.
      final metres = verticalCm(points[i].y - points[j].y) / 100;
      peak = math.max(peak, metres / seconds);
    }
    return peak;
  }

  /// The points in a frame of [targetAspect] that shows the same scene, for
  /// example a recorded video whose aspect differs from the analysis frames.
  /// Both are assumed to show the full height, centred.
  List<BarPathPoint> mappedTo(double targetAspect) {
    final factor = frameAspect / targetAspect;
    return [
      for (final point in points)
        BarPathPoint(
          time: point.time,
          x: 0.5 + (point.x - 0.5) * factor,
          y: point.y,
        ),
    ];
  }
}

/// Collects tracked plate positions during a recording.
class BarPathBuilder {
  BarPathBuilder({required this.frameAspect});

  final double frameAspect;
  final _points = <BarPathPoint>[];
  final _radii = <double>[];

  List<BarPathPoint> get points => List.unmodifiable(_points);

  void add(Duration time, double x, double y, double radius) {
    _points.add(BarPathPoint(time: time, x: x, y: y));
    _radii.add(radius);
  }

  void clear() {
    _points.clear();
    _radii.clear();
  }

  /// The median plate radius is robust against single bad detections.
  BarPath build() {
    if (_radii.isEmpty) return BarPath.empty;
    final sorted = [..._radii]..sort();
    return BarPath(
      points: List.unmodifiable(_points),
      plateRadius: sorted[sorted.length ~/ 2],
      frameAspect: frameAspect,
    );
  }
}
