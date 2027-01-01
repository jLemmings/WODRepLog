/// Finds the bar path in a recorded video, after the user tapped the plate.
///
/// Working on the finished video instead of live camera frames means every
/// frame is available (30 or 60 per second instead of about 15), the plate
/// can be followed forwards and backwards from the frame the user picked,
/// and the path can be cleaned up with frames on both sides of each point.
library;

import 'dart:math' as math;

import '../domain/bar_path.dart';
import 'decoded_frames.dart';
import 'plate_tracker.dart';

/// One frame of the followed plate, in pixels of the analysed frames.
class _Track {
  _Track(this.x, this.y, this.radius, this.score);

  double x;
  double y;
  final double radius;
  final double score;
}

class BarPathAnalyzer {
  const BarPathAnalyzer();

  /// How much the plate may grow or shrink on screen (it moves a little
  /// towards or away from the camera).
  static const _minSize = 0.8;
  static const _maxSize = 1.25;

  /// Gaps up to this many frames are filled in; the bar moves smoothly.
  static const _maxFilledGap = 12;

  /// Rim score a circle needs right at the predicted position, and from a
  /// radius away; in between it grows linearly.
  static const _nearScore = 0.3;
  static const _farScore = 0.55;

  /// Fastest plausible plate movement per frame, in plate radii: well above
  /// a snatch at 30 fps.
  static const _maxSpeed = 1.0;

  /// The plate the user tapped at ([x], [y]) (fractions of the frame), or
  /// null when there is no plate-like circle there. Plates with a radius
  /// between 3 % and 26 % of the frame width are looked for.
  PlateCircle? plateAt(LumaFrame frame, double x, double y) {
    // With the whole lift (about 2.2 m) in the picture, a 45 cm plate is at
    // most about a quarter of the frame width, even filmed upright. Plates
    // are looked for in overlapping size bands, so a band never mixes a
    // small plate with large ragged "circles" made of unrelated edges.
    const bands = [
      (0.03, 0.06),
      (0.045, 0.09),
      (0.06, 0.12),
      (0.08, 0.16),
      (0.1, 0.2),
      (0.13, 0.26),
    ];
    final w = frame.width;
    final tapX = x * w;
    final tapY = y * frame.height;
    PlateCircle? nearest;
    var best = 0.0;

    void consider(PlateCircle circle) {
      // A tap anywhere on the plate counts, not only near its centre.
      final d = circle.distanceTo(x, y, frame.aspect);
      if (d > circle.radius * 1.15) return;
      // The most complete rim wins: a busy gym makes ragged "circles" out
      // of unrelated edges, a real plate has a clean rim.
      final value = circle.score * (1 - 0.3 * d / circle.radius);
      if (value > best) {
        best = value;
        nearest = circle;
      }
    }

    for (final (minR, maxR) in bands) {
      // Both the whole frame and a window around the tap: edges count as
      // strong relative to the area searched, so a blurred rim can stand
      // out in one and not the other.
      final reach = maxR * w * 2.4;
      final left = (tapX - reach).floor();
      final top = (tapY - reach).floor();
      final size = (reach * 2).ceil();
      final areas = [
        (frame, 0, 0),
        (
          frame.crop(left, top, size, size),
          left.clamp(0, w - 1),
          top.clamp(0, frame.height - 1),
        ),
      ];
      for (final (area, x0, y0) in areas) {
        if (area.width < 16 || area.height < 16) continue;
        final detector = PlateDetector(
          minRadius: minR * w / area.width,
          maxRadius: maxR * w / area.width,
          // Only a clearly visible plate: the whole path hangs on it.
          minScore: 0.45,
        );
        for (final found in detector.detect(area, maxCandidates: 10)) {
          consider(
            PlateCircle(
              x: (x0 + found.x * area.width) / w,
              y: (y0 + found.y * area.height) / frame.height,
              radius: found.radius * area.width / w,
              score: found.score,
            ),
          );
        }
      }
    }
    return nearest;
  }

  /// Follows [plate], seen in frame [startIndex], through [frames] from
  /// [firstIndex] to [lastIndex] (both included; default: all frames).
  /// [onProgress] gets the share of frames done, from 0 to 1.
  BarPath analyze(
    DecodedFrames frames, {
    required int startIndex,
    required PlateCircle plate,
    int firstIndex = 0,
    int? lastIndex,
    void Function(double progress)? onProgress,
  }) {
    final reader = frames.open();
    try {
      return analyzeWith(
        frameCount: frames.length,
        read: reader.read,
        timeOf: frames.timeOf,
        frameAspect: frames.aspect,
        startIndex: startIndex,
        plate: plate,
        firstIndex: firstIndex,
        lastIndex: lastIndex,
        onProgress: onProgress,
      );
    } finally {
      reader.close();
    }
  }

  /// [analyze] on any frame source (used by tests).
  BarPath analyzeWith({
    required int frameCount,
    required LumaFrame Function(int index) read,
    required Duration Function(int index) timeOf,
    required double frameAspect,
    required int startIndex,
    required PlateCircle plate,
    int firstIndex = 0,
    int? lastIndex,
    void Function(double progress)? onProgress,
  }) {
    final firstFrame = math.max(0, firstIndex);
    final lastFrame = math.min(frameCount - 1, lastIndex ?? frameCount - 1);
    if (startIndex < firstFrame || startIndex > lastFrame) {
      throw RangeError.range(startIndex, firstFrame, lastFrame, 'startIndex');
    }
    final total = lastFrame - firstFrame + 1;
    final first = read(startIndex);
    final width = first.width;
    final height = first.height;
    final start = _Track(
      plate.x * width,
      plate.y * height,
      plate.radius * width,
      1,
    );

    final tracks = List<_Track?>.filled(frameCount, null);
    tracks[startIndex] = start;
    var done = 1;
    void progress() {
      done++;
      if (onProgress != null && done % 10 == 0) {
        onProgress(done / total);
      }
    }

    // Forwards, then backwards from the tapped frame.
    for (final step in const [1, -1]) {
      var last = start;
      var lastIndex = startIndex;
      var vx = 0.0;
      var vy = 0.0;
      for (
        var i = startIndex + step;
        i >= firstFrame && i <= lastFrame;
        i += step
      ) {
        final gap = (i - lastIndex).abs();
        final predictedX = last.x + vx * gap;
        final predictedY = last.y + vy * gap;
        final found = _find(read(i), predictedX, predictedY, start.radius, gap);
        progress();
        if (found == null) continue;
        tracks[i] = found;
        final stepX = (found.x - last.x) / gap;
        final stepY = (found.y - last.y) / gap;
        // A short gap gives a reliable speed; after a long one, start over.
        final trust = gap <= 3 ? 0.7 : 1.0;
        vx = trust * stepX + (1 - trust) * vx;
        vy = trust * stepY + (1 - trust) * vy;
        final speed = math.sqrt(vx * vx + vy * vy);
        final maxSpeed = _maxSpeed * start.radius;
        if (speed > maxSpeed) {
          vx *= maxSpeed / speed;
          vy *= maxSpeed / speed;
        }
        last = found;
        lastIndex = i;
      }
    }
    onProgress?.call(1);

    _dropOutliers(tracks, start.radius);
    final filled = _fillGaps(tracks);
    _smooth(filled);

    final builder = BarPathBuilder(frameAspect: frameAspect);
    for (var i = 0; i < frameCount; i++) {
      final track = filled[i];
      if (track == null) continue;
      builder.add(
        timeOf(i),
        track.x / width,
        track.y / height,
        track.radius / width,
      );
    }
    return builder.build();
  }

  /// The plate in [frame] near the prediction, or null. The search window
  /// grows with every missed frame, up to the whole frame.
  _Track? _find(LumaFrame frame, double px, double py, double radius, int gap) {
    // At 30 fps a snatch moves the bar up to about half a plate radius per
    // frame; allow well more than that, and more after misses.
    final reach = radius * math.min(1.0 + 0.8 * gap, 12.0);
    final margin = radius * _maxSize + 2;
    final left = (px - reach - margin).floor();
    final top = (py - reach - margin).floor();
    final size = ((reach + margin) * 2).ceil();
    final window = frame.crop(left, top, size, size);
    if (window.width < radius * 2 || window.height < radius * 2) return null;
    final x0 = left.clamp(0, frame.width - 1);
    final y0 = top.clamp(0, frame.height - 1);

    final detector = PlateDetector(
      minRadius: radius * _minSize / window.width,
      maxRadius: radius * _maxSize / window.width,
      minScore: 0.3,
    );
    _Track? best;
    var bestValue = 0.0;
    for (final circle in detector.detect(window, maxCandidates: 8)) {
      final cx = x0 + circle.x * window.width;
      final cy = y0 + circle.y * window.height;
      final d = math.sqrt(math.pow(cx - px, 2) + math.pow(cy - py, 2));
      if (d > reach) continue;
      // The further from where the plate should be, the cleaner the rim
      // must be: a blurred plate is found right where it is expected, while
      // the gym is full of other round things of about the same size.
      final needed =
          _nearScore + (_farScore - _nearScore) * math.min(1, d / radius);
      if (circle.score < needed) continue;
      final closeness = d / (reach * 0.6);
      final value = circle.score * math.exp(-closeness * closeness);
      if (value > bestValue) {
        bestValue = value;
        best = _Track(cx, cy, circle.radius * window.width, circle.score);
      }
    }
    return best;
  }

  /// Removes points that jump away from their neighbours: a wrong circle for
  /// one or two frames.
  void _dropOutliers(List<_Track?> tracks, double radius) {
    final drop = <int>[];
    for (var i = 0; i < tracks.length; i++) {
      final track = tracks[i];
      if (track == null) continue;
      final xs = <double>[];
      final ys = <double>[];
      for (var j = i - 3; j <= i + 3; j++) {
        if (j == i || j < 0 || j >= tracks.length) continue;
        final other = tracks[j];
        if (other == null) continue;
        xs.add(other.x);
        ys.add(other.y);
      }
      if (xs.length < 2) continue;
      final dx = track.x - _median(xs);
      final dy = track.y - _median(ys);
      if (math.sqrt(dx * dx + dy * dy) > radius * 0.6) drop.add(i);
    }
    for (final i in drop) {
      tracks[i] = null;
    }
  }

  /// Fills short gaps by straight lines between the points around them.
  List<_Track?> _fillGaps(List<_Track?> tracks) {
    final out = List<_Track?>.of(tracks);
    int? previous;
    for (var i = 0; i < tracks.length; i++) {
      if (tracks[i] == null) continue;
      final p = previous;
      if (p != null && i - p > 1 && i - p <= _maxFilledGap + 1) {
        final a = tracks[p]!;
        final b = tracks[i]!;
        for (var j = p + 1; j < i; j++) {
          final t = (j - p) / (i - p);
          out[j] = _Track(
            a.x + (b.x - a.x) * t,
            a.y + (b.y - a.y) * t,
            a.radius + (b.radius - a.radius) * t,
            0,
          );
        }
      }
      previous = i;
    }
    return out;
  }

  /// Centred smoothing over 5 frames, within each continuous stretch, so the
  /// path loses its jitter without lagging behind the bar.
  void _smooth(List<_Track?> tracks) {
    const weights = [1.0, 2.0, 3.0, 2.0, 1.0];
    final xs = [for (final t in tracks) t?.x];
    final ys = [for (final t in tracks) t?.y];
    for (var i = 0; i < tracks.length; i++) {
      final track = tracks[i];
      if (track == null) continue;
      var sx = 0.0, sy = 0.0, sw = 0.0;
      for (var k = -2; k <= 2; k++) {
        final j = i + k;
        if (j < 0 || j >= tracks.length) continue;
        final x = xs[j];
        final y = ys[j];
        if (x == null || y == null) continue;
        sx += x * weights[k + 2];
        sy += y * weights[k + 2];
        sw += weights[k + 2];
      }
      track
        ..x = sx / sw
        ..y = sy / sw;
    }
  }

  static double _median(List<double> values) {
    final sorted = [...values]..sort();
    final mid = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[mid]
        : (sorted[mid - 1] + sorted[mid]) / 2;
  }
}
