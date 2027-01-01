import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'package:wodreplog/application/bar_path_analyzer.dart';
import 'package:wodreplog/application/decoded_frames.dart';
import 'package:wodreplog/application/plate_tracker.dart';
import 'package:wodreplog/domain/bar_path.dart';
import 'package:wodreplog/services/platform_services.dart';
import 'package:wodreplog/services/recording_processor.dart';
import 'package:wodreplog/ui/barpath/bar_path_pick_screen.dart';
import 'package:wodreplog/ui/barpath/bar_path_result_screen.dart';
import 'package:wodreplog/ui/barpath/bar_path_screen.dart';

import '../support/fake_camera.dart';
import '../support/fake_video_player.dart';
import '../support/plate_scene.dart';
import '../support/test_app.dart';

class _FakeOverlay implements VideoOverlayService {
  VideoOverlayRequest? request;

  @override
  MethodChannel get channel => throw UnimplementedError();

  @override
  Future<String> embedOverlay(VideoOverlayRequest request) async {
    this.request = request;
    await File(request.outputPath).writeAsString('proof');
    return request.outputPath;
  }
}

class _FakeGallery implements GalleryService {
  final saved = <String>[];

  @override
  Future<void> saveVideo(String path) async => saved.add(path);
}

const _frameCount = 30;

/// Writes the synthetic lift as decoded frames.
DecodedFrames _writeLift(String outputPath) {
  final bytes = BytesBuilder();
  for (var i = 0; i < _frameCount; i++) {
    bytes.add(liftFrame(i).pixels);
  }
  File(outputPath).writeAsBytesSync(bytes.toBytes());
  return DecodedFrames(
    path: outputPath,
    width: sceneWidth,
    height: sceneHeight,
    timestampsUs: [for (var i = 0; i < _frameCount; i++) i * 33333],
  );
}

void main() {
  late Directory temp;
  late VideoPlayerPlatform originalPlayer;
  late _FakeOverlay overlay;
  late _FakeGallery gallery;

  setUpAll(() => originalPlayer = VideoPlayerPlatform.instance);

  setUp(() {
    VideoPlayerPlatform.instance = FakeVideoPlayerPlatform();
    temp = Directory.systemTemp.createTempSync('wodreplog_barpath_screens');
    overlay = _FakeOverlay();
    gallery = _FakeGallery();
  });

  tearDown(() {
    VideoPlayerPlatform.instance = originalPlayer;
    temp.deleteSync(recursive: true);
  });

  RecordingProcessor processor() => RecordingProcessor(
    recordingsDirectory: () async => Directory(p.join(temp.path, 'out')),
    overlayService: overlay,
    galleryService: gallery,
  );

  /// Lets file work and the fake player finish.
  Future<void> pumpIo(WidgetTester tester, [int rounds = 10]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  group('pick screen', () {
    late String videoPath;
    late FakeVideoFrames frames;
    late List<({int start, int first, int last, PlateCircle plate})> runs;

    setUp(() {
      videoPath = p.join(temp.path, 'camera_1.mp4');
      File(videoPath).writeAsStringSync('video');
      frames = FakeVideoFrames(build: _writeLift);
      runs = [];
    });

    /// Runs the real analysis, on this isolate.
    Future<BarPath> runHere(
      DecodedFrames decoded, {
      required int startIndex,
      required PlateCircle plate,
      required int firstIndex,
      required int lastIndex,
      void Function(double progress)? onProgress,
    }) async {
      runs.add((
        start: startIndex,
        first: firstIndex,
        last: lastIndex,
        plate: plate,
      ));
      return const BarPathAnalyzer().analyze(
        decoded,
        startIndex: startIndex,
        plate: plate,
        firstIndex: firstIndex,
        lastIndex: lastIndex,
        onProgress: onProgress,
      );
    }

    Future<void> open(WidgetTester tester) async {
      final app = await createTestApp(
        tester,
        recordingProcessor: processor(),
        videoFrames: frames,
      );
      await pumpScreen(
        tester,
        app,
        Launcher(
          (context) => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  BarPathPickScreen(videoPath: videoPath, runAnalysis: runHere),
            ),
          ),
        ),
      );
      await tester.tap(find.text('launch'));
      await tester.pump();
      await pumpIo(tester);
      await tester.pumpAndSettle();
    }

    /// Taps the video at a point given in scene pixels.
    Future<void> tapScene(WidgetTester tester, double x, double y) async {
      final rect = tester.getRect(find.byKey(BarPathPickScreen.videoKey));
      await tester.tapAt(
        rect.topLeft +
            Offset(x / sceneWidth * rect.width, y / sceneHeight * rect.height),
      );
      await tester.pump();
    }

    testWidgets('asks for the plate once the video is prepared', (
      tester,
    ) async {
      await open(tester);
      expect(frames.decoded, [videoPath]);
      expect(find.text('TAP THE PLATE'), findsOneWidget);
      expect(
        find.text(
          'Find a frame where the plate is clearly visible '
          'and tap its centre.',
        ),
        findsOneWidget,
      );
      final analyse = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Analyse'),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        ),
      );
      expect(analyse.onPressed, isNull);
    });

    testWidgets('shows progress while the video is prepared', (tester) async {
      frames.gate = Completer<void>();
      await open(tester);
      expect(find.text('Preparing the video…'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      frames.gate!.complete();
      await pumpIo(tester);
      expect(find.text('Preparing the video…'), findsNothing);
    });

    testWidgets('a tap next to the plate finds nothing', (tester) async {
      await open(tester);
      await tapScene(tester, 100, 190);
      expect(
        find.text('No plate found there. Tap the centre of the plate.'),
        findsOneWidget,
      );
    });

    testWidgets('analyses from the tapped plate and saves the video', (
      tester,
    ) async {
      await open(tester);
      // The first frame: the plate rests at (50, 160).
      await tapScene(tester, 50.5, 160.5);
      expect(
        find.text('Plate selected. Wrong one? Tap the right plate.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Analyse'));
      await pumpIo(tester, 30);
      await tester.pumpAndSettle();

      final run = runs.single;
      expect(run.start, 0);
      expect((run.first, run.last), (0, _frameCount - 1));
      expect(run.plate.radius * sceneWidth, closeTo(liftPlateRadius, 2));
      expect(find.byType(BarPathResultScreen), findsOneWidget);
      expect(gallery.saved, hasLength(1));
      final request = overlay.request!;
      expect(request.barPath, hasLength(_frameCount));
      expect(request.barPathAspect, sceneWidth / sceneHeight);
      expect(request.metadataLines.map((line) => line.label), [
        'Horizontal range',
        'Peak bar speed',
      ]);
      // The screen let go of its files: the video went to the processor.
      expect(File(videoPath).existsSync(), isFalse);
      expect(File('$videoPath.frames').existsSync(), isFalse);
    });

    testWidgets('frame buttons step through the video', (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Next frame'));
      await pumpIo(tester, 3);
      await tester.tap(find.byTooltip('Next frame'));
      await pumpIo(tester, 3);
      await tester.tap(find.byTooltip('Previous frame'));
      await pumpIo(tester, 3);
      // Frame 1 of the lift still shows the plate at rest.
      await tapScene(tester, 50.5, 160.5);
      await tester.tap(find.text('Analyse'));
      await pumpIo(tester, 30);
      expect(runs.single.start, 1);
    });

    testWidgets('the plate must be inside the analysed part', (tester) async {
      await open(tester);
      await tapScene(tester, 50.5, 160.5);
      // Move the start of the range to the end.
      final slider = find.byType(RangeSlider);
      final rect = tester.getRect(slider);
      await tester.dragFrom(
        Offset(rect.left + 24, rect.center.dy),
        Offset(rect.width, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Analyse'));
      await tester.pump();
      expect(
        find.textContaining('picked outside the analysed part'),
        findsOneWidget,
      );
      expect(runs, isEmpty);
    });

    testWidgets('leaving asks first and then deletes the recording', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Discard this video?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(BarPathPickScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      await pumpIo(tester);
      expect(find.byType(BarPathPickScreen), findsNothing);
      expect(File(videoPath).existsSync(), isFalse);
      expect(File('$videoPath.frames').existsSync(), isFalse);
    });

    testWidgets('says so where the analysis is not available', (tester) async {
      frames = FakeVideoFrames(error: MissingPluginException());
      await open(tester);
      expect(
        find.text('Bar path analysis is not available on this device.'),
        findsOneWidget,
      );
      // Nothing to lose: leaving does not ask.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(BarPathPickScreen), findsNothing);
    });

    group('fits a small phone', () {
      setUpAll(loadAppFonts);

      for (final language in ['en', 'de']) {
        testWidgets(language, (tester) async {
          final app = await createTestApp(
            tester,
            recordingProcessor: processor(),
            videoFrames: frames,
          );
          await pumpScreen(
            tester,
            app,
            BarPathPickScreen(videoPath: videoPath, runAnalysis: runHere),
            locale: Locale(language),
          );
          tester.view.physicalSize = const Size(320, 640) * 3;
          tester.view.devicePixelRatio = 3;
          await pumpIo(tester);
          await tester.pumpAndSettle();
          await tapScene(tester, 50.5, 160.5);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(RangeSlider), findsOneWidget);
        });
      }
    });

    testWidgets('shows a decoding error', (tester) async {
      frames = FakeVideoFrames(
        error: PlatformException(code: 'decode_failed', message: 'bad file'),
      );
      await open(tester);
      expect(
        find.text('The video could not be read: bad file'),
        findsOneWidget,
      );
    });
  });

  group('camera screen', () {
    late FakeCameraPlatform camera;
    late CameraPlatform originalCamera;
    late FakeVideoFrames frames;

    setUp(() {
      originalCamera = CameraPlatform.instance;
      camera = FakeCameraPlatform(recordingsDirectory: temp);
      CameraPlatform.instance = camera;
      frames = FakeVideoFrames()..gate = Completer<void>();
    });

    tearDown(() => CameraPlatform.instance = originalCamera);

    Future<void> open(WidgetTester tester) async {
      final app = await createTestApp(
        tester,
        cameras: const [backCamera, frontCamera],
        recordingProcessor: processor(),
        videoFrames: frames,
      );
      await pumpScreen(tester, app, const BarPathScreen());
    }

    testWidgets('films with the back camera and explains the flow', (
      tester,
    ) async {
      await open(tester);
      expect(camera.activeCamera, backCamera);
      expect(find.textContaining('You pick the plate afterwards'), findsOne);
    });

    testWidgets('switches to the front camera and back', (tester) async {
      await open(tester);
      final button = find.ancestor(
        of: find.byTooltip('Switch camera'),
        matching: find.byType(IconButton),
      );
      await tester.tap(button);
      await settle(tester);
      expect(camera.activeCamera, frontCamera);
      expect(camera.maxOpen, 1);

      await tester.tap(button);
      await settle(tester);
      expect(camera.activeCamera, backCamera);
    });

    testWidgets('after filming the plate is picked on the recording', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.text('START'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byTooltip('Switch camera'), findsNothing);

      await tester.tap(find.text('STOP'));
      await pumpUntil(tester, find.byType(BarPathPickScreen));
      await tester.pump(const Duration(milliseconds: 500));

      expect(frames.decoded.single, p.join(temp.path, 'camera_1.mp4'));
      // The camera is closed while the video is analysed.
      expect(camera.openCameras, 0);

      frames.gate!.complete();
      await pumpIo(tester);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await pumpIo(tester);
      // Not available here (the fake has no frames): leaving does not ask.
      expect(find.byType(BarPathPickScreen), findsNothing);
      await settle(tester);
      expect(camera.openCameras, 1);
    });
  });
}
