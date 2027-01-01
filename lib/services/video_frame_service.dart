import 'package:flutter/services.dart';

import '../application/decoded_frames.dart';

/// Decodes a recorded video into small grayscale frames for the bar path
/// analysis. Android only: other platforms throw [MissingPluginException].
class VideoFrameService {
  const VideoFrameService({
    this.channel = const MethodChannel(
      'ch.joshuahemmings.wodreplog/video_frames',
    ),
  });

  final MethodChannel channel;

  /// Frames are about this many pixels on their long side: enough to find a
  /// plate precisely, small enough to analyse a whole lift in seconds.
  static const longSide = 320;

  /// Writes the frames of [videoPath] to [outputPath]. [onProgress] gets the
  /// share of the video decoded, from 0 to 1.
  Future<DecodedFrames> decode(
    String videoPath, {
    required String outputPath,
    void Function(double progress)? onProgress,
  }) async {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'progress') {
        onProgress?.call((call.arguments as num).toDouble());
      }
    });
    try {
      final result = await channel.invokeMapMethod<String, Object?>(
        'decodeFrames',
        {
          'inputPath': videoPath,
          'outputPath': outputPath,
          'longSide': longSide,
          'maxFps': 60,
        },
      );
      if (result == null) {
        throw PlatformException(code: 'decode_failed', message: 'No result');
      }
      return DecodedFrames(
        path: outputPath,
        width: result['width']! as int,
        height: result['height']! as int,
        timestampsUs: List<int>.from(result['timestampsUs']! as List),
      );
    } finally {
      channel.setMethodCallHandler(null);
    }
  }
}
