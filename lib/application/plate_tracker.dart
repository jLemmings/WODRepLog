/// Finds barbell plates in video frames, filmed from the side.
///
/// From the side a plate is a clear circle, so the detector looks for
/// circles: edge pixels vote for the centre that lies one radius away along
/// their gradient (a Hough transform), and every candidate is checked for
/// how much of its rim is actually there. Frames are small (about 320 px on
/// the long side), which keeps this fast in Dart. Following the plate
/// through a video is [BarPathAnalyzer]'s job (bar_path_analyzer.dart).
library;

import 'dart:math' as math;
import 'dart:typed_data';

/// A grayscale image, row-major, in upright orientation.
class LumaFrame {
  LumaFrame(this.width, this.height, this.pixels)
    : assert(pixels.length >= width * height);

  final int width;
  final int height;
  final Uint8List pixels;

  double get aspect => width / height;

  /// The part of the frame from ([left], [top]), [cropWidth] × [cropHeight]
  /// pixels, clamped to the frame.
  LumaFrame crop(int left, int top, int cropWidth, int cropHeight) {
    final x0 = left.clamp(0, width - 1);
    final y0 = top.clamp(0, height - 1);
    final w = math.min(cropWidth, width - x0);
    final h = math.min(cropHeight, height - y0);
    final out = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      final from = (y0 + y) * width + x0;
      out.setRange(y * w, y * w + w, pixels, from);
    }
    return LumaFrame(w, h, out);
  }
}

/// A circle found in a frame. [x] and [y] are fractions of the frame width
/// and height, [radius] is a fraction of the width.
class PlateCircle {
  const PlateCircle({
    required this.x,
    required this.y,
    required this.radius,
    required this.score,
  });

  final double x;
  final double y;
  final double radius;

  /// Share of the rim that has an edge, from 0 to 1.
  final double score;

  /// Distance to ([px], [py]) in fractions of the frame width.
  double distanceTo(double px, double py, double aspect) {
    final dx = x - px;
    final dy = (y - py) / aspect;
    return math.sqrt(dx * dx + dy * dy);
  }
}

class PlateDetector {
  const PlateDetector({
    this.minRadius = 0.06,
    this.maxRadius = 0.35,
    this.minScore = 0.3,
  });

  /// Smallest and largest plate radius looked for, as fractions of the width.
  final double minRadius;
  final double maxRadius;

  /// Candidates whose rim is less complete than this are dropped.
  final double minScore;

  static const _sectors = 48;

  /// Circles in [frame], most plate-like first.
  List<PlateCircle> detect(LumaFrame frame, {int maxCandidates = 6}) {
    final w = frame.width;
    final h = frame.height;
    if (w < 16 || h < 16) return const [];
    final rMin = math.max(3, (minRadius * w).round());
    final rMax = math.max(rMin + 2, (maxRadius * w).round());

    final edges = _edges(frame);
    if (edges.count == 0) return const [];

    // Each edge pixel votes for centres one radius away, on both sides (the
    // plate may be darker or lighter than what is behind it).
    final acc = Int32List(w * h);
    for (var i = 0; i < edges.count; i++) {
      final x = edges.x[i];
      final y = edges.y[i];
      final nx = edges.nx[i];
      final ny = edges.ny[i];
      for (var r = rMin; r <= rMax; r++) {
        var cx = (x + nx * r).round();
        var cy = (y + ny * r).round();
        if (cx >= 0 && cx < w && cy >= 0 && cy < h) acc[cy * w + cx]++;
        cx = (x - nx * r).round();
        cy = (y - ny * r).round();
        if (cx >= 0 && cx < w && cy >= 0 && cy < h) acc[cy * w + cx]++;
      }
    }
    final smooth = _box3(acc, w, h);

    final circles = <PlateCircle>[];
    final suppressed = Uint8List(w * h);
    for (var n = 0; n < maxCandidates * 2; n++) {
      var best = -1;
      var bestValue = 0;
      for (var i = 0; i < smooth.length; i++) {
        if (suppressed[i] == 0 && smooth[i] > bestValue) {
          bestValue = smooth[i];
          best = i;
        }
      }
      if (best < 0 || bestValue < 9) break;
      final px = best % w;
      final py = best ~/ w;
      _suppress(suppressed, w, h, px, py, rMin);

      final (cx, cy) = _refine(smooth, w, h, px, py);
      final circle = _fitRadius(edges, cx, cy, rMin, rMax, w, h);
      if (circle != null && circle.score >= minScore) circles.add(circle);
    }

    // Plates are big: among similar rims, prefer the larger circle.
    double rank(PlateCircle c) => c.score * (0.6 + 0.4 * c.radius / maxRadius);
    circles.sort((a, b) => rank(b).compareTo(rank(a)));
    return circles.take(maxCandidates).toList();
  }

  /// Sobel edges stronger than most of the frame, with unit gradients.
  _Edges _edges(LumaFrame frame) {
    final w = frame.width;
    final h = frame.height;
    final p = frame.pixels;
    final mags = Int32List(w * h);
    final histogram = Int32List(256);
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        final gx =
            (p[i - w + 1] + 2 * p[i + 1] + p[i + w + 1]) -
            (p[i - w - 1] + 2 * p[i - 1] + p[i + w - 1]);
        final gy =
            (p[i + w - 1] + 2 * p[i + w] + p[i + w + 1]) -
            (p[i - w - 1] + 2 * p[i - w] + p[i - w + 1]);
        final mag = gx.abs() + gy.abs();
        mags[i] = mag;
        histogram[math.min(255, mag >> 3)]++;
      }
    }
    // Keep the strongest ~12% of pixels, and never faint noise.
    final total = (w - 2) * (h - 2);
    var threshold = 255;
    var seen = 0;
    while (threshold > 0 && seen + histogram[threshold] < total * 0.12) {
      seen += histogram[threshold];
      threshold--;
    }
    final minMag = math.max(60, threshold << 3);

    final edges = _Edges(total);
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        final mag = mags[i];
        if (mag < minMag) continue;
        final gx =
            (p[i - w + 1] + 2 * p[i + 1] + p[i + w + 1]) -
            (p[i - w - 1] + 2 * p[i - 1] + p[i + w - 1]);
        final gy =
            (p[i + w - 1] + 2 * p[i + w] + p[i + w + 1]) -
            (p[i - w - 1] + 2 * p[i - w] + p[i - w + 1]);
        final length = math.sqrt(gx * gx + gy * gy);
        if (length == 0) continue;
        edges.add(x, y, gx / length, gy / length);
      }
    }
    return edges;
  }

  Int32List _box3(Int32List src, int w, int h) {
    final out = Int32List(w * h);
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        var sum = 0;
        for (var dy = -1; dy <= 1; dy++) {
          final row = (y + dy) * w + x;
          sum += src[row - 1] + src[row] + src[row + 1];
        }
        out[y * w + x] = sum;
      }
    }
    return out;
  }

  void _suppress(Uint8List mask, int w, int h, int px, int py, int radius) {
    for (
      var y = math.max(0, py - radius);
      y <= math.min(h - 1, py + radius);
      y++
    ) {
      for (
        var x = math.max(0, px - radius);
        x <= math.min(w - 1, px + radius);
        x++
      ) {
        mask[y * w + x] = 1;
      }
    }
  }

  /// Sub-pixel centre: the vote-weighted mean around the peak.
  (double, double) _refine(Int32List acc, int w, int h, int px, int py) {
    var sum = 0.0, sx = 0.0, sy = 0.0;
    for (var y = math.max(0, py - 2); y <= math.min(h - 1, py + 2); y++) {
      for (var x = math.max(0, px - 2); x <= math.min(w - 1, px + 2); x++) {
        final v = acc[y * w + x].toDouble();
        sum += v;
        sx += v * x;
        sy += v * y;
      }
    }
    return sum == 0 ? (px.toDouble(), py.toDouble()) : (sx / sum, sy / sum);
  }

  /// Measures the circle around (cx, cy): the plate rim is the largest radius
  /// that edges cover from (nearly) all directions, which skips the hub and
  /// inner rings. The centre and radius are then refined by a least-squares
  /// circle fit through the rim edges.
  PlateCircle? _fitRadius(
    _Edges edges,
    double cx,
    double cy,
    int rMin,
    int rMax,
    int w,
    int h,
  ) {
    // For every radius, which of the sectors around the centre have a rim
    // edge (one bit per sector).
    final masks = List<int>.filled(rMax + 3, 0);
    for (var i = 0; i < edges.count; i++) {
      final dx = edges.x[i] - cx;
      final dy = edges.y[i] - cy;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d == 0 || d < rMin - 1 || d > rMax + 1) continue;
      // Rim edges point straight at (or away from) the centre.
      final along = (dx * edges.nx[i] + dy * edges.ny[i]) / d;
      if (along.abs() < 0.9) continue;
      masks[d.round()] |= 1 << _sector(dx, dy);
    }
    final coverage = List<int>.filled(rMax + 2, 0);
    var top = 0;
    for (var r = rMin; r <= rMax; r++) {
      coverage[r] = _bitCount(masks[r - 1] | masks[r] | masks[r + 1]);
      top = math.max(top, coverage[r]);
    }
    if (top == 0) return null;
    var hi = rMax;
    while (coverage[hi] < top * 0.85) {
      hi--;
    }
    var lo = hi;
    while (lo - 1 >= rMin && coverage[lo - 1] >= top * 0.85) {
      lo--;
    }
    var radius = (lo + hi) / 2;
    final score = coverage[hi] / _sectors;

    final fit = _circleFit(edges, cx, cy, radius);
    if (fit != null &&
        (fit.$3 / radius - 1).abs() < 0.15 &&
        math.sqrt(math.pow(fit.$1 - cx, 2) + math.pow(fit.$2 - cy, 2)) <
            radius * 0.3) {
      (cx, cy, radius) = fit;
    }
    return PlateCircle(
      x: (cx + 0.5) / w,
      y: (cy + 0.5) / h,
      radius: radius / w,
      score: score,
    );
  }

  int _sector(double dx, double dy) {
    final angle = math.atan2(dy, dx) + math.pi;
    return math.min(_sectors - 1, (angle / (2 * math.pi) * _sectors).floor());
  }

  static int _bitCount(int value) {
    var count = 0;
    var v = value;
    while (v != 0) {
      v &= v - 1;
      count++;
    }
    return count;
  }

  /// Least-squares (Kasa) circle through the rim edges near [radius].
  (double, double, double)? _circleFit(
    _Edges edges,
    double cx,
    double cy,
    double radius,
  ) {
    var n = 0;
    var sx = 0.0, sy = 0.0, sxx = 0.0, syy = 0.0, sxy = 0.0;
    var sz = 0.0, sxz = 0.0, syz = 0.0;
    for (var i = 0; i < edges.count; i++) {
      final x = edges.x[i].toDouble();
      final y = edges.y[i].toDouble();
      final dx = x - cx;
      final dy = y - cy;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d == 0 || (d - radius).abs() > 2) continue;
      if (((dx * edges.nx[i] + dy * edges.ny[i]) / d).abs() < 0.9) continue;
      final z = x * x + y * y;
      n++;
      sx += x;
      sy += y;
      sxx += x * x;
      syy += y * y;
      sxy += x * y;
      sz += z;
      sxz += x * z;
      syz += y * z;
    }
    if (n < 12) return null;
    // Solve [sxx sxy sx; sxy syy sy; sx sy n] (a, b, c) = -(sxz, syz, sz)
    // for the circle x² + y² + ax + by + c = 0.
    final m = [
      [sxx, sxy, sx, -sxz],
      [sxy, syy, sy, -syz],
      [sx, sy, n.toDouble(), -sz],
    ];
    for (var col = 0; col < 3; col++) {
      var pivot = col;
      for (var row = col + 1; row < 3; row++) {
        if (m[row][col].abs() > m[pivot][col].abs()) pivot = row;
      }
      if (m[pivot][col].abs() < 1e-9) return null;
      final swap = m[col];
      m[col] = m[pivot];
      m[pivot] = swap;
      for (var row = 0; row < 3; row++) {
        if (row == col) continue;
        final factor = m[row][col] / m[col][col];
        for (var k = col; k < 4; k++) {
          m[row][k] -= factor * m[col][k];
        }
      }
    }
    final a = m[0][3] / m[0][0];
    final b = m[1][3] / m[1][1];
    final c = m[2][3] / m[2][2];
    final r2 = a * a / 4 + b * b / 4 - c;
    if (r2 <= 0) return null;
    return (-a / 2, -b / 2, math.sqrt(r2));
  }
}

class _Edges {
  _Edges(int capacity)
    : x = Int32List(capacity),
      y = Int32List(capacity),
      nx = Float32List(capacity),
      ny = Float32List(capacity);

  final Int32List x;
  final Int32List y;
  final Float32List nx;
  final Float32List ny;
  int count = 0;

  void add(int px, int py, double gx, double gy) {
    x[count] = px;
    y[count] = py;
    nx[count] = gx;
    ny[count] = gy;
    count++;
  }
}
