import 'dart:async';
import 'dart:io';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:wodreplog/domain/qualifiers.dart';
import 'package:wodreplog/domain/workout_timer.dart';
import 'package:wodreplog/services/platform_services.dart';
import 'package:wodreplog/services/recording_processor.dart';
import 'package:wodreplog/ui/workout/overlay_panel.dart';
import 'package:wodreplog/ui/workout/recorder_screen.dart';
import 'package:wodreplog/ui/workout/session_widgets.dart';
import 'package:wodreplog/ui/workout/workout_labels.dart';

import '../support/fake_camera.dart';
import '../support/test_app.dart';

class FakeOverlayService implements VideoOverlayService {
  FakeOverlayService({this.fail = false});

  final bool fail;
  VideoOverlayRequest? lastRequest;

  @override
  MethodChannel get channel => throw UnimplementedError();

  @override
  Future<String> embedOverlay(VideoOverlayRequest request) async {
    lastRequest = request;
    if (fail) throw Exception('encoder crashed');
    await File(request.outputPath).writeAsString('proof');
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
    saved.add(path);
  }
}

void main() {
  late Directory temp;
  late FakeCameraPlatform camera;
  late FakeOverlayService overlay;
  late FakeGalleryService gallery;
  late FakeVideoShare share;
  late CameraPlatform originalPlatform;

  setUpAll(() => originalPlatform = CameraPlatform.instance);

  setUp(() {
    temp = Directory.systemTemp.createTempSync('wodreplog_recorder');
    camera = FakeCameraPlatform(recordingsDirectory: temp);
    CameraPlatform.instance = camera;
    overlay = FakeOverlayService();
    gallery = FakeGalleryService();
    share = FakeVideoShare();
  });

  tearDown(() {
    CameraPlatform.instance = originalPlatform;
    temp.deleteSync(recursive: true);
  });

  final amrap = WorkoutTimerConfiguration.amrap(totalSeconds: 600);

  SessionSetup setup({
    WorkoutTimerConfiguration? config,
    QualifierEntry? qualifier,
  }) => SessionSetup(
    name: 'Cindy',
    configuration: config ?? amrap,
    countdownSeconds: 0,
    athleteName: 'Sam',
    eventName: 'Garage Games',
    qualifier: qualifier,
  );

  Future<TestApp> open(
    WidgetTester tester,
    SessionSetup setup, {
    List<CameraDescription> cameras = const [backCamera],
    bool settleAfter = true,
  }) async {
    final app = await createTestApp(
      tester,
      cameras: cameras,
      recordingProcessor: RecordingProcessor(
        recordingsDirectory: () async => Directory(p.join(temp.path, 'out')),
        overlayService: overlay,
        galleryService: gallery,
      ),
      videoShare: share,
    );
    await pumpScreen(
      tester,
      app,
      RecorderScreen(setup: setup),
      settleAfter: settleAfter,
    );
    return app;
  }

  group('camera setup', () {
    testWidgets('opens the back camera at 720p', (tester) async {
      final app = await open(
        tester,
        setup(),
        cameras: const [frontCamera, backCamera],
      );

      expect(camera.activeCamera, backCamera);
      expect(camera.presets, [ResolutionPreset.high]);
      expect(find.byKey(const ValueKey('preview-1')), findsOneWidget);
      expect(find.text('START'), findsOneWidget);
      expect(find.byTooltip('Switch camera'), findsOneWidget);
      expect(app.wakelock.enabled, isTrue);
      // Athlete, event and workout are previewed before recording.
      expect(find.text('Sam'), findsOneWidget);
      expect(find.text('Garage Games'), findsOneWidget);
      expect(find.text('Cindy'), findsOneWidget);
    });

    testWidgets('without a camera it says so', (tester) async {
      await open(tester, setup(), cameras: const []);
      expect(find.text('No camera available on this device.'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
      expect(camera.created, isEmpty);
    });

    testWidgets('falls back to a lower resolution', (tester) async {
      camera.initErrors.add(
        PlatformException(
          code: 'CameraAccess',
          message: 'No supported surface combination is found',
        ),
      );
      await open(tester, setup());

      expect(camera.presets, [ResolutionPreset.high, ResolutionPreset.medium]);
      expect(find.text('START'), findsOneWidget);
      // The failed controller was released before the next one opened.
      expect(camera.maxOpen, 1);
      expect(camera.openCameras, 1);
    });

    testWidgets('shows the error with a retry when nothing works', (
      tester,
    ) async {
      camera.initErrors.addAll([
        PlatformException(code: 'CameraAccess', message: 'surface combination'),
        PlatformException(code: 'CameraAccess', message: 'surface combination'),
      ]);
      await open(tester, setup());

      expect(find.text('The camera could not be started.'), findsOneWidget);
      // The raw message is folded away under "Details".
      expect(find.text('surface combination'), findsNothing);
      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      expect(find.text('surface combination'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await settle(tester);
      expect(find.text('START'), findsOneWidget);
      expect(camera.openCameras, 1);
    });

    testWidgets('a denied permission is not retried at lower resolution', (
      tester,
    ) async {
      camera.initErrors.add(
        PlatformException(code: 'CameraAccessDenied', message: 'denied'),
      );
      await open(tester, setup());

      expect(camera.initializeCalls, 1);
      expect(find.text('The camera could not be started.'), findsOneWidget);
    });

    testWidgets(
      'resuming during the permission prompt does not open a second camera',
      (tester) async {
        // The permission prompt pauses the app while the first setup waits.
        camera.initGate = Completer<void>();
        await open(tester, setup(), settleAfter: false);
        await tester.pump();
        expect(camera.created, hasLength(1));

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();

        camera.initGate!.complete();
        camera.initGate = null;
        await settle(tester);

        expect(camera.created, hasLength(1));
        expect(camera.maxOpen, 1);
        expect(find.text('START'), findsOneWidget);
        expect(find.text('The camera could not be started.'), findsNothing);
      },
    );

    testWidgets('the camera is released in the background and reopened', (
      tester,
    ) async {
      await open(tester, setup());
      expect(camera.openCameras, 1);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await settle(tester);
      expect(camera.openCameras, 0);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      expect(camera.openCameras, 1);
      expect(camera.maxOpen, 1);
      expect(find.text('START'), findsOneWidget);
    });

    testWidgets('switches between cameras one at a time', (tester) async {
      await open(tester, setup(), cameras: const [backCamera, frontCamera]);

      await tester.tap(find.byTooltip('Switch camera'));
      await settle(tester);
      expect(camera.activeCamera, frontCamera);
      expect(camera.maxOpen, 1);

      await tester.tap(find.byTooltip('Switch camera'));
      await settle(tester);
      expect(camera.activeCamera, backCamera);
    });

    testWidgets('leaving the screen releases the camera', (tester) async {
      final app = await open(tester, setup());
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      expect(camera.openCameras, 0);
      expect(app.wakelock.enabled, isFalse);
    });
  });

  group('recording', () {
    Future<void> startRecording(WidgetTester tester) async {
      await tester.tap(find.text('START'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> stopRecording(WidgetTester tester, Finder until) async {
      await tester.tap(find.text('STOP'));
      await pumpUntil(tester, until);
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('records, burns in the overlay and saves the result', (
      tester,
    ) async {
      final app = await open(tester, setup());
      await startRecording(tester);

      expect(camera.isRecording, isTrue);
      expect(find.text('REC'), findsOneWidget);
      expect(find.byTooltip('Switch camera'), findsNothing);
      await tester.tap(find.text('0 rounds'));
      await tester.pump();
      await tester.tap(find.text('1 round'));
      await tester.pump();
      expect(find.text('2 rounds'), findsOneWidget);

      await stopRecording(tester, find.text('Save result'));

      expect(camera.isRecording, isFalse);
      expect(
        find.text('Video with overlay saved to the gallery'),
        findsOneWidget,
      );
      expect(gallery.saved, hasLength(1));
      final request = overlay.lastRequest!;
      expect(request.metadataLines.map((line) => line.value), [
        'Sam',
        'Garage Games',
        'Cindy',
      ]);
      expect(request.timerFrames, isNotEmpty);

      await tester.tap(find.text('Save'));
      await pumpUntil(tester, find.text('Result saved'));
      final result = (await tester.runAsync(app.workouts.results))!.single;
      expect(result.name, 'Cindy');
      expect(result.rounds, 2);
      expect(result.videoSaved, isTrue);
    });

    testWidgets('round controls do not cover the overlay panels', (
      tester,
    ) async {
      await open(tester, setup());
      await startRecording(tester);

      final controls = tester.getRect(find.byType(ScoreControls));
      for (final panel in tester.widgetList<OverlayPanel>(
        find.byType(OverlayPanel),
      )) {
        final lines = panel.lines.map((line) => line.value).toList();
        final box = tester.getRect(
          find
              .descendant(
                of: find.byWidget(panel),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        expect(
          controls.overlaps(box),
          isFalse,
          reason: 'controls overlap the panel showing $lines',
        );
      }
      await stopRecording(tester, find.text('Save result'));
    });

    testWidgets('a failed overlay still saves the plain video', (tester) async {
      overlay = FakeOverlayService(fail: true);
      final app = await open(tester, setup());
      await startRecording(tester);
      await stopRecording(tester, find.text('Save result'));

      expect(
        find.text(
          'The overlay could not be added. '
          'The original video was saved to the gallery.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Save'));
      await pumpUntil(tester, find.text('Result saved'));
      final result = (await tester.runAsync(app.workouts.results))!.single;
      expect(result.videoSaved, isTrue);
    });

    testWidgets('a failed gallery save keeps the video and says where', (
      tester,
    ) async {
      gallery = FakeGalleryService(fail: true);
      final app = await open(tester, setup());
      await startRecording(tester);
      await stopRecording(tester, find.text('Save result'));

      expect(
        find.textContaining('Could not save to the gallery'),
        findsOneWidget,
      );
      await tester.tap(find.text('Save'));
      await pumpUntil(tester, find.text('Result saved'));
      final result = (await tester.runAsync(app.workouts.results))!.single;
      expect(result.videoSaved, isFalse);
    });

    testWidgets('a recording error is shown and nothing starts', (
      tester,
    ) async {
      camera.startError = PlatformException(code: 'busy', message: 'in use');
      await open(tester, setup());
      await tester.tap(find.text('START'));
      await tester.pump();

      expect(
        find.text('Error starting video recording: in use'),
        findsOneWidget,
      );
      expect(find.text('REC'), findsNothing);
      expect(find.text('START'), findsOneWidget);
    });

    testWidgets('going to the background ends the take and keeps it', (
      tester,
    ) async {
      await open(tester, setup());
      await startRecording(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await pumpUntil(tester, find.text('Save result'));
      expect(camera.recordings, 1);
      expect(gallery.saved, hasLength(1));
    });

    testWidgets('a qualifier recording saves an attempt with the video', (
      tester,
    ) async {
      final app = await open(
        tester,
        setup(
          qualifier: QualifierEntry(
            id: '',
            event: 'Open 2026',
            workout: '26.3',
            division: QualifierDivision.foundations,
            scoreType: QualifierScoreType.roundsReps,
            performedAt: DateTime(2026, 3, 6),
          ),
        ),
      );
      await startRecording(tester);
      await tester.tap(find.text('0 rounds'));
      await tester.pump();
      await stopRecording(tester, find.text('LOG ATTEMPT'));

      await tester.ensureVisible(find.text('Save attempt'));
      await tester.pump();
      await tester.tap(find.text('Save attempt'));
      await pumpUntil(tester, find.text('Attempt saved'));

      final attempt = (await tester.runAsync(app.qualifiers.all))!.single;
      expect(attempt.event, 'Open 2026');
      expect(attempt.workout, '26.3');
      expect(attempt.division, QualifierDivision.foundations);
      expect(attempt.rounds, 1);
      expect(attempt.videoSaved, isTrue);
      expect(await tester.runAsync(app.workouts.results), isEmpty);
    });

    testWidgets('a recording without a timer only saves the video', (
      tester,
    ) async {
      final app = await open(
        tester,
        const SessionSetup(
          name: 'Skill work',
          configuration: null,
          countdownSeconds: 0,
        ),
      );
      await startRecording(tester);
      expect(find.byType(FilledButton), findsNothing);
      await stopRecording(
        tester,
        find.text('Video with overlay saved to the gallery'),
      );

      expect(find.text('Save result'), findsNothing);
      expect(await tester.runAsync(app.workouts.results), isEmpty);
      expect(find.text('START'), findsOneWidget);
    });
  });
  group('YouTube upload', () {
    Directory out() => Directory(p.join(temp.path, 'out'));
    Directory sharedDir() =>
        Directory(p.join(out().path, RecordingProcessor.sharedFolderName));

    /// Videos still waiting in the recordings folder (not handed over).
    List<String> keptVideos() => out()
        .listSync()
        .whereType<File>()
        .map((file) => p.basename(file.path))
        .toList();

    /// Records a take and saves its result, up to the YouTube offer.
    Future<void> recordAndSave(WidgetTester tester) async {
      await tester.tap(find.text('START'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('STOP'));
      await pumpUntil(tester, find.text('Save result'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Save'));
      await pumpUntil(tester, find.text('Upload to YouTube'));
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> choose(WidgetTester tester, String label) async {
      await tester.tap(find.text(label));
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('offers both versions after the result is saved', (
      tester,
    ) async {
      final app = await open(tester, setup());
      await recordAndSave(tester);

      expect(await tester.runAsync(app.workouts.results), hasLength(1));
      expect(find.text('With overlay'), findsOneWidget);
      expect(find.text('Without overlay'), findsOneWidget);
      expect(find.text('Not now'), findsOneWidget);
      expect(keptVideos(), hasLength(2));
    });

    testWidgets('uploads the overlay version', (tester) async {
      await open(tester, setup());
      await recordAndSave(tester);
      await choose(tester, 'With overlay');

      final shared = share.shared.single;
      expect(shared.title, 'Cindy');
      expect(p.dirname(shared.path), sharedDir().path);
      expect(File(shared.path).readAsStringSync(), 'proof');
      expect(keptVideos(), isEmpty, reason: 'the original is deleted');
      expect(find.text('Upload to YouTube'), findsNothing);
    });

    testWidgets('uploads the original without overlay', (tester) async {
      await open(tester, setup());
      await recordAndSave(tester);
      await choose(tester, 'Without overlay');

      final shared = share.shared.single;
      expect(p.dirname(shared.path), sharedDir().path);
      expect(File(shared.path).readAsStringSync(), 'video 1');
      expect(keptVideos(), isEmpty, reason: 'the overlay copy is deleted');
    });

    testWidgets('not now deletes the kept videos', (tester) async {
      await open(tester, setup());
      await recordAndSave(tester);
      await choose(tester, 'Not now');

      expect(share.shared, isEmpty);
      expect(keptVideos(), isEmpty);
      expect(sharedDir().existsSync(), isFalse);
    });

    testWidgets('without an overlay there is a single upload button', (
      tester,
    ) async {
      overlay = FakeOverlayService(fail: true);
      await open(tester, setup());
      await recordAndSave(tester);

      expect(find.text('With overlay'), findsNothing);
      expect(find.text('Without overlay'), findsNothing);
      await choose(tester, 'Upload video');
      expect(File(share.shared.single.path).readAsStringSync(), 'video 1');
      expect(keptVideos(), isEmpty);
    });

    testWidgets('no offer when the video only stayed in app storage', (
      tester,
    ) async {
      gallery = FakeGalleryService(fail: true);
      await open(tester, setup());
      await tester.tap(find.text('START'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('STOP'));
      await pumpUntil(tester, find.text('Save result'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Save'));
      await pumpUntil(tester, find.text('Result saved'));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Upload to YouTube'), findsNothing);
      // The kept copy is the user's only video: it stays where we said.
      expect(keptVideos(), hasLength(1));
    });

    testWidgets('a failed share says so', (tester) async {
      share.error = Exception('no app');
      await open(tester, setup());
      await recordAndSave(tester);
      await choose(tester, 'With overlay');

      expect(find.textContaining('Could not open YouTube'), findsOneWidget);
    });

    testWidgets('a recording without a timer is offered too', (tester) async {
      await open(
        tester,
        const SessionSetup(
          name: 'Skill work',
          configuration: null,
          countdownSeconds: 0,
          athleteName: 'Sam',
        ),
      );
      await tester.tap(find.text('START'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('STOP'));
      await pumpUntil(tester, find.text('Upload to YouTube'));
      await tester.pump(const Duration(milliseconds: 500));
      await choose(tester, 'With overlay');

      expect(share.shared.single.title, 'Skill work');
    });
  });
}
