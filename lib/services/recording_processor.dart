import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../domain/bar_path.dart';
import '../domain/overlay_lines.dart';
import 'platform_services.dart';

/// Everything the native renderer needs: the text to draw, already localized
/// and computed per second of video.
class VideoOverlayRequest {
  const VideoOverlayRequest({
    required this.inputPath,
    required this.outputPath,
    required this.metadataLines,
    required this.timerFrames,
    this.barPath = const [],
    this.barPathAspect = 1,
  });

  final String inputPath;
  final String outputPath;

  /// Shown for the whole video (athlete, event, workout).
  final List<OverlayLine> metadataLines;

  /// Timer lines for each second of video; index = second.
  final List<List<OverlayLine>> timerFrames;

  /// Tracked bar positions, drawn as a growing line. Coordinates refer to an
  /// upright frame of [barPathAspect] (width / height); the renderer maps
  /// them onto the video.
  final List<BarPathPoint> barPath;
  final double barPathAspect;

  bool get hasContent =>
      metadataLines.isNotEmpty ||
      timerFrames.any((frame) => frame.isNotEmpty) ||
      barPath.isNotEmpty;

  Map<String, Object?> toChannelArguments() => {
    'inputPath': inputPath,
    'outputPath': outputPath,
    'metadataLines': metadataLines.map((line) => line.toJson()).toList(),
    'timerFrames': [
      for (final frame in timerFrames)
        frame.map((line) => line.toJson()).toList(),
    ],
    if (barPath.isNotEmpty) ...{
      'barPath': [for (final point in barPath) point.toJson()],
      'barPathAspect': barPathAspect,
    },
  };
}

class VideoOverlayService {
  const VideoOverlayService({
    this.channel = const MethodChannel(
      'ch.joshuahemmings.wodreplog/video_overlay',
    ),
  });

  final MethodChannel channel;

  /// Renders the overlay into a new file and returns its path.
  /// Throws when the platform has no renderer or rendering fails.
  Future<String> embedOverlay(VideoOverlayRequest request) async {
    final result = await channel.invokeMethod<String>(
      'embedOverlay',
      request.toChannelArguments(),
    );
    return result ?? request.outputPath;
  }
}

enum RecordingOutcomeKind {
  /// Saved to the gallery with the overlay burned in.
  savedWithOverlay,

  /// Saved to the gallery without overlay (none requested).
  savedPlain,

  /// The overlay failed; the original video was saved instead.
  savedWithoutOverlay,

  /// The gallery save failed; the video is kept in app storage.
  keptLocally,
}

class RecordingOutcome {
  const RecordingOutcome(
    this.kind, {
    this.localPath,
    this.error,
    this.videoPath,
  });

  final RecordingOutcomeKind kind;

  /// Where the video is kept when it could not be saved to the gallery.
  final String? localPath;
  final Object? error;

  /// The finished video in app storage, when the caller asked to keep it
  /// (for example to play it back). The caller deletes it when done.
  final String? videoPath;

  bool get isInGallery => kind != RecordingOutcomeKind.keptLocally;
}

/// Turns a finished camera recording into a gallery video without ever
/// losing it: the recording is moved to app storage first, the overlay is
/// optional, and local files are only deleted once the gallery has a copy.
class RecordingProcessor {
  const RecordingProcessor({
    required this.recordingsDirectory,
    this.overlayService = const VideoOverlayService(),
    this.galleryService = const GalleryService(),
  });

  final Future<Directory> Function() recordingsDirectory;
  final VideoOverlayService overlayService;
  final GalleryService galleryService;

  Future<RecordingOutcome> process({
    required String recordedPath,
    required VideoOverlayRequest Function(String inputPath, String outputPath)
    buildRequest,
    bool keepVideo = false,
  }) async {
    final directory = await recordingsDirectory();
    await directory.create(recursive: true);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final rawPath = p.join(directory.path, 'wod_$stamp.mp4');
    await _move(recordedPath, rawPath);

    final request = buildRequest(
      rawPath,
      p.join(directory.path, 'wod_${stamp}_proof.mp4'),
    );

    var kind = RecordingOutcomeKind.savedPlain;
    var toSave = rawPath;
    Object? overlayError;
    if (request.hasContent) {
      try {
        toSave = await overlayService.embedOverlay(request);
        kind = RecordingOutcomeKind.savedWithOverlay;
      } catch (error) {
        overlayError = error;
        kind = RecordingOutcomeKind.savedWithoutOverlay;
        toSave = rawPath;
        await _deleteQuietly(request.outputPath);
      }
    }

    try {
      await galleryService.saveVideo(toSave);
    } catch (error) {
      if (toSave != rawPath) await _deleteQuietly(rawPath);
      return RecordingOutcome(
        RecordingOutcomeKind.keptLocally,
        localPath: toSave,
        error: error,
      );
    }

    if (keepVideo) {
      if (toSave != rawPath) await _deleteQuietly(rawPath);
      return RecordingOutcome(kind, error: overlayError, videoPath: toSave);
    }
    await _deleteQuietly(rawPath);
    if (toSave != rawPath) await _deleteQuietly(toSave);
    return RecordingOutcome(kind, error: overlayError);
  }

  Future<void> _move(String from, String to) async {
    final source = File(from);
    try {
      await source.rename(to);
    } on FileSystemException {
      // Different volumes: copy, then remove the original.
      await source.copy(to);
      await _deleteQuietly(from);
    }
  }

  Future<void> _deleteQuietly(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Best effort cleanup.
    }
  }
}
