import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/domain/bar_path.dart';

BarPathPoint _p(int ms, double x, double y) =>
    BarPathPoint(time: Duration(milliseconds: ms), x: x, y: y);

void main() {
  // A 9:16 frame where the plate radius is 0.25 of the width: the frame is
  // 4 plate radii = 2 plate diameters = 90 cm wide, and 160 cm tall.
  BarPath path(List<BarPathPoint> points) =>
      BarPath(points: points, plateRadius: 0.25, frameAspect: 9 / 16);

  test('converts frame fractions to centimetres via the plate', () {
    final p = path([_p(0, 0, 0), _p(1, 0, 0)]);
    expect(p.horizontalCm(1), closeTo(90, 1e-9));
    expect(p.verticalCm(1), closeTo(160, 1e-9));
  });

  test('measures drift, travel and peak speed', () {
    final stats = path([
      _p(0, 0.50, 0.80),
      _p(200, 0.45, 0.70),
      _p(400, 0.55, 0.50),
      _p(600, 0.52, 0.30),
    ]).stats!;
    expect(stats.horizontalRangeCm, closeTo(0.10 * 90, 1e-9));
    expect(stats.maxLeftCm, closeTo(0.05 * 90, 1e-9));
    expect(stats.maxRightCm, closeTo(0.05 * 90, 1e-9));
    expect(stats.verticalTravelCm, closeTo(0.50 * 160, 1e-9));
    // Fastest 200 ms: 0.2 of the height = 32 cm in 0.2 s = 1.6 m/s.
    expect(stats.peakSpeedMetersPerSecond, closeTo(1.6, 1e-9));
  });

  test('a bar moving down has no upward speed', () {
    final stats = path([_p(0, 0.5, 0.3), _p(500, 0.5, 0.8)]).stats!;
    expect(stats.peakSpeedMetersPerSecond, 0);
  });

  test('too little tracking has no stats', () {
    expect(path([_p(0, 0.5, 0.5)]).stats, isNull);
    expect(BarPath.empty.stats, isNull);
  });

  test('maps points into a frame with another aspect', () {
    // Same height, but the target is twice as wide: everything moves
    // halfway towards the centre horizontally.
    final mapped = BarPath(
      points: [_p(0, 0, 0.2), _p(1, 1, 0.8)],
      plateRadius: 0.2,
      frameAspect: 0.5,
    ).mappedTo(1.0);
    expect(mapped[0].x, closeTo(0.25, 1e-9));
    expect(mapped[1].x, closeTo(0.75, 1e-9));
    expect(mapped[1].y, 0.8);
  });

  test('the builder uses the median plate radius', () {
    final builder = BarPathBuilder(frameAspect: 0.5)
      ..add(Duration.zero, 0.5, 0.5, 0.20)
      ..add(const Duration(milliseconds: 66), 0.5, 0.4, 0.90)
      ..add(const Duration(milliseconds: 133), 0.5, 0.3, 0.21);
    final path = builder.build();
    expect(path.plateRadius, 0.21);
    expect(path.points, hasLength(3));
    expect(path.points[1].toJson(), {'t': 66, 'x': 0.5, 'y': 0.4});

    builder.clear();
    expect(builder.build().isEmpty, isTrue);
  });
}
