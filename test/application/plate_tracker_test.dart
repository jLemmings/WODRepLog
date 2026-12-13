import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/application/plate_tracker.dart';

const _w = 112;
const _h = 200;

/// A side view: gradient wall, a rack with vertical bars, a lifter-like
/// blob, a small round clock and a dark plate with a light hub. [blur]
/// smears the plate vertically like a fast pull does.
LumaFrame scene({
  List<(double, double, double)> plates = const [],
  int blur = 0,
  int seed = 0,
}) {
  final random = math.Random(seed);
  final pixels = Uint8List(_w * _h);
  for (var y = 0; y < _h; y++) {
    for (var x = 0; x < _w; x++) {
      var v = 150 + 40 * y / _h;
      if ((x ~/ 14) % 5 == 0) v -= 60;
      final bx = (x - 0.75 * _w) / (0.12 * _w);
      final by = (y - 0.55 * _h) / (0.3 * _h);
      if (bx * bx + by * by < 1) v = 90;
      final clock = math.pow(x - 0.2 * _w, 2) + math.pow(y - 0.12 * _h, 2);
      if (clock < math.pow(0.05 * _w, 2)) v = 230;
      var sum = 0.0;
      for (var k = -blur; k <= blur; k++) {
        var pv = v;
        for (final (cx, cy, r) in plates) {
          final d = math.sqrt(math.pow(x - cx, 2) + math.pow(y - (cy + k), 2));
          if (d < r) pv = 35;
          if (d < r * 0.22) pv = 200;
        }
        sum += pv;
      }
      // Sensor noise (Box-Muller).
      final noise =
          math.sqrt(-2 * math.log(1 - random.nextDouble())) *
          math.cos(2 * math.pi * random.nextDouble()) *
          8;
      pixels[y * _w + x] = (sum / (2 * blur + 1) + noise).round().clamp(0, 255)
          .toInt();
    }
  }
  return LumaFrame(_w, _h, pixels);
}

void main() {
  group('LumaFrame.fromPlane', () {
    // A 4 x 2 sensor image (landscape), values = index.
    final plane = Uint8List.fromList([0, 1, 2, 3, 4, 5, 6, 7]);

    LumaFrame rotate(int degrees) => LumaFrame.fromPlane(
      bytes: plane,
      width: 4,
      height: 2,
      bytesPerRow: 4,
      rotationDegrees: degrees,
      targetLongSide: 4,
    );

    test('keeps the image without rotation', () {
      final frame = rotate(0);
      expect((frame.width, frame.height), (4, 2));
      expect(frame.pixels, plane);
    });

    test('turns a sensor image upright by 90 degrees clockwise', () {
      final frame = rotate(90);
      expect((frame.width, frame.height), (2, 4));
      // Clockwise: the bottom-left of the sensor image is now top-left.
      expect(frame.pixels, [4, 0, 5, 1, 6, 2, 7, 3]);
    });

    test('180 and 270 degrees', () {
      expect(rotate(180).pixels, [7, 6, 5, 4, 3, 2, 1, 0]);
      final frame = rotate(270);
      expect((frame.width, frame.height), (2, 4));
      expect(frame.pixels, [3, 7, 2, 6, 1, 5, 0, 4]);
    });

    test('downsamples to the target size and honours row padding', () {
      // 8 x 4 image with 2 bytes of padding per row; value = x + 10 * y.
      final padded = Uint8List(10 * 4);
      for (var y = 0; y < 4; y++) {
        for (var x = 0; x < 8; x++) {
          padded[y * 10 + x] = x + 10 * y;
        }
      }
      final frame = LumaFrame.fromPlane(
        bytes: padded,
        width: 8,
        height: 4,
        bytesPerRow: 10,
        rotationDegrees: 0,
        targetLongSide: 4,
      );
      expect((frame.width, frame.height), (4, 2));
      expect(frame.pixels, [0, 2, 4, 6, 20, 22, 24, 26]);
    });
  });

  group('PlateDetector', () {
    const detector = PlateDetector();

    void expectPlate(PlateCircle circle, double cx, double cy, double r) {
      expect((circle.x * _w - (cx + 0.5)).abs(), lessThan(2.5));
      expect((circle.y * _h - (cy + 0.5)).abs(), lessThan(2.5));
      expect(circle.radius * _w, closeTo(r, r * 0.06));
    }

    test('finds the plate in a busy side view', () {
      final circles = detector.detect(scene(plates: [(56, 120, 28)]));
      expect(circles, isNotEmpty);
      expectPlate(circles.first, 56, 120, 28);
      expect(circles.first.score, greaterThan(PlateTracker.lockScore));
    });

    test('measures the rim, not the hub, even with motion blur', () {
      final circles = detector.detect(
        scene(plates: [(70, 150, 35)], blur: 3, seed: 3),
      );
      expectPlate(circles.first, 70, 150, 35);
    });

    test('finds small and large plates', () {
      expectPlate(
        detector.detect(scene(plates: [(30, 170, 15)], seed: 5)).first,
        30,
        170,
        15,
      );
      expectPlate(
        detector.detect(scene(plates: [(56, 100, 38)], blur: 4, seed: 6)).first,
        56,
        100,
        38,
      );
    });

    test('nothing plate-like when there is no plate', () {
      for (var seed = 0; seed < 3; seed++) {
        final circles = detector.detect(scene(seed: seed));
        expect(
          circles.where((c) => c.score >= PlateTracker.lockScore),
          isEmpty,
        );
      }
    });
  });

  group('PlateTracker', () {
    /// A snatch-like pull: 5 still frames, then the bar rises 90 px with an
    /// S-curve of [amplitude] px, blurred by its speed.
    (double, double, int) liftAt(int frame, {double amplitude = 6}) {
      final u = ((frame - 5) / 25).clamp(0.0, 1.0).toDouble();
      final cy = 150 - 90 * (0.5 - 0.5 * math.cos(math.pi * u));
      final cx = 56 + amplitude * math.sin(2 * math.pi * u);
      final speed = 90 * math.pi / 50 * math.sin(math.pi * u);
      return (cx, cy, (speed * 0.6).round());
    }

    test('locks on after a few frames and follows a curved pull', () {
      final tracker = PlateTracker();
      var tracked = 0;
      for (var frame = 0; frame < 40; frame++) {
        final (cx, cy, blur) = liftAt(frame, amplitude: 10);
        final circle = tracker.update(
          scene(plates: [(cx, cy, 24)], blur: blur, seed: frame),
        );
        if (frame == PlateTracker.confirmFrames - 1) {
          expect(tracker.state, PlateTrackState.locked);
        }
        if (circle == null) continue;
        tracked++;
        // Horizontal position is what the bar path is about.
        expect(
          (circle.x * _w - (cx + 0.5)).abs(),
          lessThan(4.5),
          reason: 'frame $frame',
        );
        expect((circle.y * _h - (cy + 0.5)).abs(), lessThan(8));
      }
      // A blurred frame may be skipped now and then; the path just has a
      // point less there.
      expect(tracked, greaterThanOrEqualTo(35));
    });

    test('keeps the plate through a short occlusion', () {
      final tracker = PlateTracker();
      var lockedAfter = 0;
      for (var frame = 0; frame < 40; frame++) {
        final (cx, cy, blur) = liftAt(frame);
        final hidden = frame >= 15 && frame <= 17;
        final circle = tracker.update(
          scene(plates: hidden ? [] : [(cx, cy, 24)], blur: blur, seed: frame),
        );
        if (hidden) {
          // Not found, but not given up either.
          expect(tracker.state, PlateTrackState.lost);
        } else if (frame > 17 && circle != null) {
          lockedAfter++;
          expect((circle.x * _w - (cx + 0.5)).abs(), lessThan(4.5));
        }
      }
      expect(lockedAfter, greaterThanOrEqualTo(18));
    });

    test('does not lock onto the background', () {
      final tracker = PlateTracker();
      for (var frame = 0; frame < 6; frame++) {
        tracker.update(scene(seed: frame));
      }
      expect(tracker.state, PlateTrackState.searching);
      expect(tracker.current, isNull);
    });

    test('a tap picks the plate the user means', () {
      final tracker = PlateTracker();
      // A big plate (auto pick) and a smaller one further down.
      LumaFrame frame(int seed) =>
          scene(plates: [(40, 60, 26), (70, 160, 18)], seed: seed);
      for (var i = 0; i < 4; i++) {
        tracker.update(frame(i));
      }
      expect(tracker.current!.y * _h, closeTo(60.5, 3));

      tracker.selectNear(70.5 / _w, 165 / _h);
      tracker.update(frame(9));
      expect(tracker.state, PlateTrackState.locked);
      expect(tracker.current!.x * _w, closeTo(70.5, 3));
      expect(tracker.current!.y * _h, closeTo(160.5, 3));
    });
  });
}
