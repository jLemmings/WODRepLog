import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/application/plate_tracker.dart';

import '../support/plate_scene.dart';

const _w = sceneWidth;
const _h = sceneHeight;

/// A clean plate rim scores well above this; background "circles" below.
const _plateLike = 0.62;

void main() {
  group('LumaFrame.crop', () {
    // 4 × 3 frame with pixel value = index.
    final frame = LumaFrame(
      4,
      3,
      Uint8List.fromList(List.generate(12, (i) => i)),
    );

    test('copies the window', () {
      final window = frame.crop(1, 1, 2, 2);
      expect((window.width, window.height), (2, 2));
      expect(window.pixels, [5, 6, 9, 10]);
    });

    test('is clamped to the frame', () {
      final window = frame.crop(-3, 2, 10, 10);
      expect((window.width, window.height), (4, 1));
      expect(window.pixels, [8, 9, 10, 11]);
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
      expect(circles.first.score, greaterThan(_plateLike));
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
        expect(circles.where((c) => c.score >= _plateLike), isEmpty);
      }
    });
  });
}
