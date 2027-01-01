import 'dart:math' as math;
import 'dart:typed_data';

import 'package:wodreplog/application/plate_tracker.dart';

/// Size of the synthetic frames.
const sceneWidth = 112;
const sceneHeight = 200;

/// A side view: gradient wall, a rack with vertical bars, a lifter-like
/// blob, a small round clock and a dark plate with a light hub. [blur]
/// smears the plate vertically like a fast pull does.
LumaFrame scene({
  List<(double, double, double)> plates = const [],
  int blur = 0,
  int seed = 0,
}) {
  final random = math.Random(seed);
  final pixels = Uint8List(sceneWidth * sceneHeight);
  for (var y = 0; y < sceneHeight; y++) {
    for (var x = 0; x < sceneWidth; x++) {
      var v = 150 + 40 * y / sceneHeight;
      if ((x ~/ 14) % 5 == 0) v -= 60;
      final bx = (x - 0.75 * sceneWidth) / (0.12 * sceneWidth);
      final by = (y - 0.55 * sceneHeight) / (0.3 * sceneHeight);
      if (bx * bx + by * by < 1) v = 90;
      final clock =
          math.pow(x - 0.2 * sceneWidth, 2) +
          math.pow(y - 0.12 * sceneHeight, 2);
      if (clock < math.pow(0.05 * sceneWidth, 2)) v = 230;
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
      pixels[y * sceneWidth + x] = (sum / (2 * blur + 1) + noise)
          .round()
          .clamp(0, 255)
          .toInt();
    }
  }
  return LumaFrame(sceneWidth, sceneHeight, pixels);
}

/// Radius of the plate in [liftFrame], in pixels.
const liftPlateRadius = 22.0;

/// A snatch-like pull: still for 6 frames, then the plate
/// rises 110 px in 10 frames (faster than a real snatch at 30 fps) with an
/// S-curve, then stays up. Blur follows the speed.
(double, double, int) liftAt(int frame) {
  final u = ((frame - 6) / 10).clamp(0.0, 1.0).toDouble();
  final cy = 160 - 110 * (0.5 - 0.5 * math.cos(math.pi * u));
  final cx = 50 + 8 * math.sin(2 * math.pi * u);
  final speed = 110 * math.pi / 20 * math.sin(math.pi * u);
  return (cx, cy, (speed * 0.4).round());
}

/// Frame [frame] of the pull in [liftAt].
LumaFrame liftFrame(int frame) {
  final (cx, cy, blur) = liftAt(frame);
  return scene(plates: [(cx, cy, liftPlateRadius)], blur: blur, seed: frame);
}
