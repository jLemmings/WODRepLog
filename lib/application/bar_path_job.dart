import 'dart:isolate';

import '../domain/bar_path.dart';
import 'bar_path_analyzer.dart';
import 'decoded_frames.dart';
import 'plate_tracker.dart';

/// Runs [BarPathAnalyzer.analyze] on a background isolate, so the screen
/// stays responsive. [onProgress] is called on the calling isolate.
Future<BarPath> analyzeBarPathInBackground(
  DecodedFrames frames, {
  required int startIndex,
  required PlateCircle plate,
  required int firstIndex,
  required int lastIndex,
  void Function(double progress)? onProgress,
}) async {
  final progress = ReceivePort();
  final subscription = progress.listen((message) {
    if (message is double) onProgress?.call(message);
  });
  final port = progress.sendPort;
  try {
    return await Isolate.run(
      () => const BarPathAnalyzer().analyze(
        frames,
        startIndex: startIndex,
        plate: plate,
        firstIndex: firstIndex,
        lastIndex: lastIndex,
        onProgress: port.send,
      ),
    );
  } finally {
    await subscription.cancel();
    progress.close();
  }
}
