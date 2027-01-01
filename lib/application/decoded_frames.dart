import 'dart:io';
import 'dart:typed_data';

import 'plate_tracker.dart';

/// Grayscale frames of a recorded video, decoded once into a file: every
/// frame is [width] × [height] bytes, upright, one after the other.
///
/// Plain data, so it can be sent to a background isolate.
class DecodedFrames {
  const DecodedFrames({
    required this.path,
    required this.width,
    required this.height,
    required this.timestampsUs,
  });

  /// The raw frame file.
  final String path;
  final int width;
  final int height;

  /// Presentation time of each frame in microseconds, from the video start.
  final List<int> timestampsUs;

  int get length => timestampsUs.length;
  double get aspect => width / height;

  Duration timeOf(int index) => Duration(microseconds: timestampsUs[index]);

  /// The frame shown at [time]: the last one that starts at or before it.
  int indexAt(Duration time) {
    final us = time.inMicroseconds;
    var lo = 0;
    var hi = length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (timestampsUs[mid] <= us) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// Opens the file for reading frames; close the reader when done.
  FrameReader open() => FrameReader._(this, File(path).openSync());
}

/// Reads single frames from a [DecodedFrames] file.
class FrameReader {
  FrameReader._(this.frames, this._file);

  final DecodedFrames frames;
  final RandomAccessFile _file;

  LumaFrame read(int index) {
    final size = frames.width * frames.height;
    final bytes = Uint8List(size);
    _file.setPositionSync(index * size);
    final read = _file.readIntoSync(bytes);
    if (read != size) {
      throw RangeError('Frame $index is incomplete ($read of $size bytes)');
    }
    return LumaFrame(frames.width, frames.height, bytes);
  }

  void close() => _file.closeSync();
}
