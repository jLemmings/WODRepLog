import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'package:wodreplog/domain/bar_path.dart';
import 'package:wodreplog/services/recording_processor.dart';
import 'package:wodreplog/ui/barpath/bar_path_result_screen.dart';

import '../support/fake_video_player.dart';
import '../support/test_app.dart';

void main() {
  late Directory temp;
  late FakeVideoShare share;
  late String proofPath;
  late String rawPath;
  late VideoPlayerPlatform originalPlayer;

  setUpAll(() => originalPlayer = VideoPlayerPlatform.instance);

  setUp(() {
    VideoPlayerPlatform.instance = FakeVideoPlayerPlatform();
    temp = Directory.systemTemp.createTempSync('wodreplog_barpath');
    share = FakeVideoShare();
    proofPath = p.join(temp.path, 'wod_1_proof.mp4');
    rawPath = p.join(temp.path, 'wod_1.mp4');
    File(proofPath).writeAsStringSync('proof');
    File(rawPath).writeAsStringSync('raw');
  });

  tearDown(() {
    VideoPlayerPlatform.instance = originalPlayer;
    temp.deleteSync(recursive: true);
  });

  String sharedDir() => p.join(temp.path, RecordingProcessor.sharedFolderName);

  /// Opens the result screen from a launcher, so it can be left again.
  Future<void> open(WidgetTester tester, RecordingOutcome outcome) async {
    final app = await createTestApp(
      tester,
      recordingProcessor: RecordingProcessor(
        recordingsDirectory: () async => temp,
      ),
      videoShare: share,
    );
    await pumpScreen(
      tester,
      app,
      Launcher(
        (context) => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                BarPathResultScreen(path: BarPath.empty, outcome: outcome),
          ),
        ),
      ),
    );
    await tester.tap(find.text('launch'));
    await settle(tester);
  }

  Future<void> pumpFiles(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> upload(WidgetTester tester, String choice) async {
    await tester.ensureVisible(find.text('Upload to YouTube'));
    await tester.tap(find.text('Upload to YouTube'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(choice));
    await pumpFiles(tester);
  }

  RecordingOutcome withOverlay() => RecordingOutcome(
    RecordingOutcomeKind.savedWithOverlay,
    videoPath: proofPath,
    originalPath: rawPath,
  );

  testWidgets('uploads a copy without overlay and keeps playing', (
    tester,
  ) async {
    await open(tester, withOverlay());
    await upload(tester, 'Without overlay');

    final shared = share.shared.single;
    expect(shared.title, 'Bar path');
    expect(p.dirname(shared.path), sharedDir());
    expect(File(shared.path).readAsStringSync(), 'raw');
    expect(File(rawPath).existsSync(), isTrue, reason: 'copied, not moved');
    expect(File(proofPath).existsSync(), isTrue);
  });

  testWidgets('uploads the bar path version, more than once', (tester) async {
    await open(tester, withOverlay());
    await upload(tester, 'With overlay');
    await upload(tester, 'With overlay');

    expect(share.shared, hasLength(2));
    expect(File(share.shared.last.path).readAsStringSync(), 'proof');
  });

  testWidgets('not now shares nothing', (tester) async {
    await open(tester, withOverlay());
    await upload(tester, 'Not now');
    expect(share.shared, isEmpty);
  });

  testWidgets('a single version has one upload button', (tester) async {
    await open(
      tester,
      RecordingOutcome(
        RecordingOutcomeKind.savedWithoutOverlay,
        videoPath: rawPath,
      ),
    );
    await upload(tester, 'Upload video');
    expect(File(share.shared.single.path).readAsStringSync(), 'raw');
  });

  testWidgets('a failed share says so', (tester) async {
    share.error = Exception('no app');
    await open(tester, withOverlay());
    await upload(tester, 'With overlay');
    expect(find.textContaining('Could not open YouTube'), findsOneWidget);
  });

  testWidgets('no upload for a video only kept in app storage', (tester) async {
    await open(
      tester,
      RecordingOutcome(RecordingOutcomeKind.keptLocally, localPath: proofPath),
    );
    expect(find.text('Upload to YouTube'), findsNothing);
    expect(find.text('Film again'), findsOneWidget);
  });

  testWidgets('leaving deletes both kept videos', (tester) async {
    await open(tester, withOverlay());
    await tester.ensureVisible(find.text('Film again'));
    await tester.tap(find.text('Film again'));
    await settle(tester);
    await pumpFiles(tester);

    expect(File(proofPath).existsSync(), isFalse);
    expect(File(rawPath).existsSync(), isFalse);
  });

  testWidgets('leaving keeps a video the gallery does not have', (
    tester,
  ) async {
    await open(
      tester,
      RecordingOutcome(RecordingOutcomeKind.keptLocally, localPath: proofPath),
    );
    await tester.ensureVisible(find.text('Film again'));
    await tester.tap(find.text('Film again'));
    await settle(tester);
    await pumpFiles(tester);
    expect(File(proofPath).existsSync(), isTrue);
  });
}
