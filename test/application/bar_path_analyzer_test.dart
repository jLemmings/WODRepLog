import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:wodreplog/application/bar_path_analyzer.dart';
import 'package:wodreplog/application/decoded_frames.dart';
import 'package:wodreplog/application/plate_tracker.dart';
import 'package:wodreplog/domain/bar_path.dart';

import '../support/plate_scene.dart';

const _w = sceneWidth;
const _h = sceneHeight;
const _radius = liftPlateRadius;

void main() {
  const analyzer = BarPathAnalyzer();
  const frameCount = 30;

  Duration timeOf(int i) => Duration(microseconds: i * 33333);

  BarPath run(
    LumaFrame Function(int i) frame, {
    required int start,
    PlateCircle? plate,
    int firstIndex = 0,
    int? lastIndex,
    int count = frameCount,
  }) {
    final (cx, cy, _) = liftAt(start);
    final picked =
        plate ??
        analyzer.plateAt(frame(start), (cx + 0.5) / _w, (cy + 0.5) / _h)!;
    return analyzer.analyzeWith(
      frameCount: count,
      read: frame,
      timeOf: timeOf,
      frameAspect: _w / _h,
      startIndex: start,
      plate: picked,
      firstIndex: firstIndex,
      lastIndex: lastIndex,
    );
  }

  LumaFrame lift(int i) {
    final (cx, cy, blur) = liftAt(i);
    return scene(plates: [(cx, cy, _radius)], blur: blur, seed: i);
  }

  /// The expected plate centre at [time].
  (double, double) expectedAt(Duration time) {
    final frame = (time.inMicroseconds / 33333).round();
    final (cx, cy, _) = liftAt(frame);
    return ((cx + 0.5) / _w, (cy + 0.5) / _h);
  }

  void expectOnLift(BarPath path, {double tolerance = 4}) {
    for (final point in path.points) {
      final (x, y) = expectedAt(point.time);
      expect(
        (point.x - x).abs() * _w,
        lessThan(tolerance),
        reason: 'x at ${point.time.inMilliseconds} ms',
      );
      expect(
        (point.y - y).abs() * _h,
        lessThan(tolerance * 2),
        reason: 'y at ${point.time.inMilliseconds} ms',
      );
    }
  }

  group('plateAt', () {
    test('picks the plate that was tapped', () {
      final frame = scene(plates: [(40, 60, 26), (70, 160, 18)], seed: 1);
      final upper = analyzer.plateAt(frame, 40.5 / _w, 60.5 / _h)!;
      expect(upper.x * _w, closeTo(40.5, 2.5));
      expect(upper.radius * _w, closeTo(26, 2));
      // A tap off-centre, still on the plate, counts too.
      final lower = analyzer.plateAt(frame, 76 / _w, 165 / _h)!;
      expect(lower.y * _h, closeTo(160.5, 2.5));
      expect(lower.radius * _w, closeTo(18, 2));
    });

    test('finds nothing where there is no plate', () {
      final frame = scene(plates: [(40, 60, 26)], seed: 2);
      expect(analyzer.plateAt(frame, 90 / _w, 180 / _h), isNull);
    });
  });

  group('analyze', () {
    test('follows a fast curved pull from the still start', () {
      final path = run(lift, start: 0);
      expect(path.points, hasLength(frameCount));
      expectOnLift(path);
      expect(path.plateRadius * _w, closeTo(_radius, 2));
      final stats = path.stats!;
      // 110 px with a 22 px radius plate (45 cm) is about 112 cm.
      expect(stats.verticalTravelCm, closeTo(112, 12));
    });

    test('tracks backwards too, from a tap in the middle of the pull', () {
      final path = run(lift, start: 11);
      expect(path.points, hasLength(frameCount));
      expectOnLift(path);
    });

    test('bridges frames where the plate is hidden', () {
      LumaFrame hidden(int i) {
        if (i >= 9 && i <= 11) return scene(seed: i);
        return lift(i);
      }

      final path = run(hidden, start: 0);
      // The gap is filled in with a straight line from the frames around
      // it; the real path curves a little there.
      expect(path.points, hasLength(frameCount));
      expectOnLift(path, tolerance: 8);
    });

    test('is not pulled away by another plate of the same size', () {
      LumaFrame crowded(int i) {
        final (cx, cy, blur) = liftAt(i);
        return scene(
          plates: [(cx, cy, _radius), (88, 40, _radius)],
          blur: blur,
          seed: i,
        );
      }

      final path = run(crowded, start: 0);
      expectOnLift(path);
    });

    test('only analyses the chosen part of the video', () {
      final path = run(lift, start: 8, firstIndex: 5, lastIndex: 20);
      expect(path.points.first.time, timeOf(5));
      expect(path.points.last.time, timeOf(20));
      expect(path.points, hasLength(16));
    });

    test('the picked frame must be inside the chosen part', () {
      expect(
        () => run(lift, start: 2, firstIndex: 5, lastIndex: 20),
        throwsRangeError,
      );
    });

    test('reports progress up to 1', () {
      final values = <double>[];
      final plate = analyzer.plateAt(lift(0), 50.5 / _w, 160.5 / _h)!;
      analyzer.analyzeWith(
        frameCount: frameCount,
        read: lift,
        timeOf: timeOf,
        frameAspect: _w / _h,
        startIndex: 0,
        plate: plate,
        onProgress: values.add,
      );
      expect(values, isNotEmpty);
      expect(values.last, 1);
      for (var i = 1; i < values.length; i++) {
        expect(values[i], greaterThanOrEqualTo(values[i - 1]));
      }
    });
  });

  group('DecodedFrames', () {
    late Directory temp;

    setUp(() => temp = Directory.systemTemp.createTempSync('wodreplog_frames'));
    tearDown(() => temp.deleteSync(recursive: true));

    DecodedFrames write(List<LumaFrame> frames, List<int> timestamps) {
      final file = File(p.join(temp.path, 'video.frames'));
      final bytes = BytesBuilder();
      for (final frame in frames) {
        bytes.add(frame.pixels);
      }
      file.writeAsBytesSync(bytes.toBytes());
      return DecodedFrames(
        path: file.path,
        width: frames.first.width,
        height: frames.first.height,
        timestampsUs: timestamps,
      );
    }

    test('reads single frames from the file', () {
      final frames = write(
        [for (var i = 0; i < 3; i++) lift(i * 8)],
        [0, 33333, 66666],
      );
      final reader = frames.open();
      addTearDown(reader.close);
      expect(reader.read(2).pixels, lift(16).pixels);
      expect(reader.read(0).pixels, lift(0).pixels);
      expect(frames.aspect, _w / _h);
      expect(() => reader.read(3), throwsRangeError);
    });

    test('finds the frame shown at a time', () {
      final frames = write(
        [for (var i = 0; i < 3; i++) lift(i)],
        [0, 33333, 66666],
      );
      expect(frames.indexAt(Duration.zero), 0);
      expect(frames.indexAt(const Duration(milliseconds: 40)), 1);
      expect(frames.indexAt(const Duration(seconds: 5)), 2);
      expect(frames.timeOf(1), const Duration(microseconds: 33333));
    });

    test('the whole analysis runs from the file', () {
      final frames = write(
        [for (var i = 0; i < frameCount; i++) lift(i)],
        [for (var i = 0; i < frameCount; i++) i * 33333],
      );
      final reader = frames.open();
      final plate = analyzer.plateAt(reader.read(0), 50.5 / _w, 160.5 / _h)!;
      reader.close();
      final path = analyzer.analyze(frames, startIndex: 0, plate: plate);
      expect(path.points, hasLength(frameCount));
      expectOnLift(path);
    });
  });
}
