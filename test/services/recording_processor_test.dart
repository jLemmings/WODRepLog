import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:wodreplog/domain/overlay_lines.dart';
import 'package:wodreplog/services/platform_services.dart';
import 'package:wodreplog/services/recording_processor.dart';

class FakeOverlayService implements VideoOverlayService {
  FakeOverlayService({this.fail = false});

  final bool fail;
  VideoOverlayRequest? lastRequest;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<String> embedOverlay(VideoOverlayRequest request) async {
    lastRequest = request;
    // Native side may leave a partial file behind on failure.
    await File(request.outputPath).writeAsString('proof');
    if (fail) throw Exception('encoder crashed');
    return request.outputPath;
  }
}

class FakeGalleryService implements GalleryService {
  FakeGalleryService({this.fail = false});

  final bool fail;
  final saved = <String>[];

  @override
  Future<void> saveVideo(String path) async {
    if (fail) throw Exception('no permission');
    saved.add(await File(path).readAsString());
  }
}

void main() {
  late Directory temp;
  late Directory recordings;
  late String recordedPath;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('wodreplog_test');
    recordings = Directory(p.join(temp.path, 'recordings'));
    recordedPath = p.join(temp.path, 'camera_cache.mp4');
    await File(recordedPath).writeAsString('raw');
  });

  tearDown(() => temp.delete(recursive: true));

  VideoOverlayRequest withOverlay(String input, String output) =>
      VideoOverlayRequest(
        inputPath: input,
        outputPath: output,
        metadataLines: const [OverlayLine('Athlete', 'Sam')],
        timerFrames: const [],
      );

  VideoOverlayRequest withoutOverlay(String input, String output) =>
      VideoOverlayRequest(
        inputPath: input,
        outputPath: output,
        metadataLines: const [],
        timerFrames: const [],
      );

  RecordingProcessor processor(
    FakeOverlayService overlay,
    FakeGalleryService gallery,
  ) => RecordingProcessor(
    recordingsDirectory: () async => recordings,
    overlayService: overlay,
    galleryService: gallery,
  );

  Future<List<String>> leftovers() async => (await recordings.list().toList())
      .map((f) => p.basename(f.path))
      .toList();

  test('saves the overlay video and cleans up', () async {
    final overlay = FakeOverlayService();
    final gallery = FakeGalleryService();
    final outcome = await processor(
      overlay,
      gallery,
    ).process(recordedPath: recordedPath, buildRequest: withOverlay);
    expect(outcome.kind, RecordingOutcomeKind.savedWithOverlay);
    expect(gallery.saved, ['proof']);
    expect(File(recordedPath).existsSync(), isFalse);
    expect(await leftovers(), isEmpty);
    expect(overlay.lastRequest!.inputPath, startsWith(recordings.path));
  });

  test('falls back to the raw video when the overlay fails', () async {
    final gallery = FakeGalleryService();
    final outcome = await processor(
      FakeOverlayService(fail: true),
      gallery,
    ).process(recordedPath: recordedPath, buildRequest: withOverlay);
    expect(outcome.kind, RecordingOutcomeKind.savedWithoutOverlay);
    expect(outcome.error, isNotNull);
    expect(gallery.saved, ['raw']);
    expect(await leftovers(), isEmpty);
  });

  test('skips the overlay when there is nothing to draw', () async {
    final overlay = FakeOverlayService();
    final gallery = FakeGalleryService();
    final outcome = await processor(
      overlay,
      gallery,
    ).process(recordedPath: recordedPath, buildRequest: withoutOverlay);
    expect(outcome.kind, RecordingOutcomeKind.savedPlain);
    expect(overlay.lastRequest, isNull);
    expect(gallery.saved, ['raw']);
  });

  test('keeps the video in app storage when the gallery save fails', () async {
    final outcome = await processor(
      FakeOverlayService(),
      FakeGalleryService(fail: true),
    ).process(recordedPath: recordedPath, buildRequest: withOverlay);
    expect(outcome.kind, RecordingOutcomeKind.keptLocally);
    expect(outcome.isInGallery, isFalse);
    expect(await File(outcome.localPath!).readAsString(), 'proof');
    // Only the finished proof video is kept; the raw copy is removed.
    expect(await leftovers(), [p.basename(outcome.localPath!)]);
  });

  group('kept videos', () {
    test('keepOriginal keeps both versions for the caller', () async {
      final outcome =
          await processor(FakeOverlayService(), FakeGalleryService()).process(
            recordedPath: recordedPath,
            buildRequest: withOverlay,
            keepVideo: true,
            keepOriginal: true,
          );
      expect(outcome.kind, RecordingOutcomeKind.savedWithOverlay);
      expect(await File(outcome.videoPath!).readAsString(), 'proof');
      expect(await File(outcome.originalPath!).readAsString(), 'raw');
      expect(await leftovers(), hasLength(2));
    });

    test('keepVideo alone drops the original', () async {
      final outcome =
          await processor(FakeOverlayService(), FakeGalleryService()).process(
            recordedPath: recordedPath,
            buildRequest: withOverlay,
            keepVideo: true,
          );
      expect(outcome.originalPath, isNull);
      expect(await leftovers(), [p.basename(outcome.videoPath!)]);
    });

    test('without an overlay there is only one version', () async {
      final outcome =
          await processor(FakeOverlayService(), FakeGalleryService()).process(
            recordedPath: recordedPath,
            buildRequest: withoutOverlay,
            keepVideo: true,
            keepOriginal: true,
          );
      expect(outcome.originalPath, isNull);
      expect(await File(outcome.videoPath!).readAsString(), 'raw');
    });

    test('a failed overlay keeps only the original', () async {
      final outcome =
          await processor(
            FakeOverlayService(fail: true),
            FakeGalleryService(),
          ).process(
            recordedPath: recordedPath,
            buildRequest: withOverlay,
            keepVideo: true,
            keepOriginal: true,
          );
      expect(outcome.kind, RecordingOutcomeKind.savedWithoutOverlay);
      expect(outcome.originalPath, isNull);
      expect(await File(outcome.videoPath!).readAsString(), 'raw');
      expect(await leftovers(), [p.basename(outcome.videoPath!)]);
    });

    test('a failed gallery save keeps nothing extra', () async {
      final outcome =
          await processor(
            FakeOverlayService(),
            FakeGalleryService(fail: true),
          ).process(
            recordedPath: recordedPath,
            buildRequest: withOverlay,
            keepVideo: true,
            keepOriginal: true,
          );
      expect(outcome.kind, RecordingOutcomeKind.keptLocally);
      expect(outcome.videoPath, isNull);
      expect(outcome.originalPath, isNull);
    });

    test('discard deletes a kept video', () async {
      final proc = processor(FakeOverlayService(), FakeGalleryService());
      final outcome = await proc.process(
        recordedPath: recordedPath,
        buildRequest: withOverlay,
        keepVideo: true,
        keepOriginal: true,
      );
      await proc.discard(outcome.videoPath!);
      await proc.discard(outcome.originalPath!);
      await proc.discard(outcome.originalPath!); // Already gone: no error.
      expect(await leftovers(), isEmpty);
    });
  });

  group('sharing', () {
    test('keepForSharing moves the video to the shared folder', () async {
      final proc = processor(FakeOverlayService(), FakeGalleryService());
      final outcome = await proc.process(
        recordedPath: recordedPath,
        buildRequest: withOverlay,
        keepVideo: true,
      );
      final shared = await proc.keepForSharing(outcome.videoPath!);
      expect(
        p.dirname(shared),
        p.join(recordings.path, RecordingProcessor.sharedFolderName),
      );
      expect(await File(shared).readAsString(), 'proof');
      expect(File(outcome.videoPath!).existsSync(), isFalse);
    });

    test('uses a custom shared directory', () async {
      final sharedDir = Directory(p.join(temp.path, 'cache', 'shared'));
      final proc = RecordingProcessor(
        recordingsDirectory: () async => recordings,
        sharedDirectory: () async => sharedDir,
        overlayService: FakeOverlayService(),
        galleryService: FakeGalleryService(),
      );
      final outcome = await proc.process(
        recordedPath: recordedPath,
        buildRequest: withOverlay,
        keepVideo: true,
      );
      final shared = await proc.keepForSharing(outcome.videoPath!);
      expect(p.dirname(shared), sharedDir.path);
      expect(await leftovers(), isEmpty);
    });

    test('the next recording clears shared videos older than a day', () async {
      final sharedDir = Directory(
        p.join(recordings.path, RecordingProcessor.sharedFolderName),
      );
      await sharedDir.create(recursive: true);
      final old = File(p.join(sharedDir.path, 'old.mp4'));
      final fresh = File(p.join(sharedDir.path, 'fresh.mp4'));
      await old.writeAsString('old');
      await fresh.writeAsString('fresh');
      await old.setLastModified(
        DateTime.now().subtract(
          RecordingProcessor.sharedRetention + const Duration(hours: 1),
        ),
      );

      await processor(
        FakeOverlayService(),
        FakeGalleryService(),
      ).process(recordedPath: recordedPath, buildRequest: withOverlay);

      expect(old.existsSync(), isFalse);
      expect(fresh.existsSync(), isTrue);
    });
  });

  test('channel arguments are plain maps and lists', () {
    final request = VideoOverlayRequest(
      inputPath: 'in.mp4',
      outputPath: 'out.mp4',
      metadataLines: const [OverlayLine('Event', 'Open')],
      timerFrames: const [
        [OverlayLine('AMRAP', '01:00 remaining')],
      ],
    );
    expect(request.toChannelArguments(), {
      'inputPath': 'in.mp4',
      'outputPath': 'out.mp4',
      'metadataLines': [
        {'label': 'Event', 'value': 'Open'},
      ],
      'timerFrames': [
        [
          {'label': 'AMRAP', 'value': '01:00 remaining'},
        ],
      ],
    });
  });
}
