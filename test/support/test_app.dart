import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wodreplog/app.dart';
import 'package:wodreplog/app_scope.dart';
import 'package:wodreplog/application/decoded_frames.dart';
import 'package:wodreplog/application/workout_session_controller.dart';
import 'package:wodreplog/data/repositories.dart';
import 'package:wodreplog/data/settings_controller.dart';
import 'package:wodreplog/domain/timer_cues.dart';
import 'package:wodreplog/l10n/app_localizations.dart';
import 'package:wodreplog/services/audio_cues.dart';
import 'package:wodreplog/services/data_transfer_service.dart';
import 'package:wodreplog/services/platform_services.dart';
import 'package:wodreplog/services/recording_processor.dart';
import 'package:wodreplog/services/video_frame_service.dart';
import 'package:wodreplog/services/video_share_service.dart';
import 'package:wodreplog/theme.dart';

import 'test_database.dart';

/// Records cues instead of beeping.
class FakeCuePlayer implements CuePlayer {
  final played = <TimerCue>[];
  int stops = 0;

  @override
  Future<void> play(TimerCue cue) async => played.add(cue);

  @override
  Future<void> stop() async => stops++;
}

class FakeWakelock implements WakelockService {
  bool enabled = false;
  int enables = 0;
  int disables = 0;

  @override
  Future<void> enable() async {
    enabled = true;
    enables++;
  }

  @override
  Future<void> disable() async {
    enabled = false;
    disables++;
  }
}

/// Stands in for the Android frame decoder.
class FakeVideoFrames implements VideoFrameService {
  FakeVideoFrames({this.build, this.error});

  /// Writes the frames to the output path and describes them.
  DecodedFrames Function(String outputPath)? build;

  /// Thrown instead of decoding (e.g. [MissingPluginException]).
  Object? error;

  /// When set, decoding waits for it.
  Completer<void>? gate;

  final decoded = <String>[];

  @override
  MethodChannel get channel => throw UnimplementedError();

  @override
  Future<DecodedFrames> decode(
    String videoPath, {
    required String outputPath,
    void Function(double progress)? onProgress,
  }) async {
    decoded.add(videoPath);
    onProgress?.call(0.5);
    await gate?.future;
    final failure = error;
    if (failure != null) throw failure;
    final builder = build;
    if (builder == null) throw MissingPluginException();
    return builder(outputPath);
  }
}

/// Records what would be handed to YouTube.
class FakeVideoShare implements VideoShareService {
  final shared = <({String path, String? title})>[];

  /// Set to make the next share throw.
  Object? error;

  @override
  MethodChannel get channel => throw UnimplementedError();

  @override
  Future<void> shareToYouTube(String path, {String? title}) async {
    final failure = error;
    if (failure != null) throw failure;
    shared.add((path: path, title: title));
  }

  @override
  Future<void> shareWithSystemSheet(String path, {String? title}) =>
      shareToYouTube(path, title: title);
}

class FakeAppInfo implements AppInfoService {
  const FakeAppInfo([this.version]);

  final String? version;

  @override
  MethodChannel get channel => throw UnimplementedError();

  @override
  Future<String?> versionName() async => version;
}

/// An app wired to an in-memory database and fake platform services.
class TestApp {
  TestApp._(this.db, this.deps, this.cues, this.wakelock);

  final Database db;
  final AppDependencies deps;
  final FakeCuePlayer cues;
  final FakeWakelock wakelock;

  SettingsController get settings => deps.settings;
  LiftRepository get lifts => deps.lifts;
  WorkoutRepository get workouts => deps.workouts;
  QualifierRepository get qualifiers => deps.qualifiers;

  /// Call inside `tester.runAsync`: the database runs on real async I/O.
  static Future<TestApp> create({
    Map<String, Object> prefs = const {},
    List<CameraDescription> cameras = const [],
    String? version,
    RecordingProcessor? recordingProcessor,
    Future<Directory> Function()? exportDirectory,
    DataTransferService Function(
      LiftRepository lifts,
      WorkoutRepository workouts,
      QualifierRepository qualifiers,
    )?
    dataTransfer,
    SessionClock Function()? sessionClock,
    VideoShareService? videoShare,
    VideoFrameService? videoFrames,
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    final preferences = await SharedPreferences.getInstance();
    final db = await openTestDatabase();
    final lifts = LiftRepository(db);
    final workouts = WorkoutRepository(db);
    final qualifiers = QualifierRepository(db);
    final cues = FakeCuePlayer();
    final wakelock = FakeWakelock();
    final deps = AppDependencies(
      settings: SettingsController(preferences),
      lifts: lifts,
      workouts: workouts,
      qualifiers: qualifiers,
      cameras: cameras,
      recordingProcessor:
          recordingProcessor ??
          RecordingProcessor(
            recordingsDirectory: () async => Directory.systemTemp,
          ),
      dataTransfer:
          dataTransfer?.call(lifts, workouts, qualifiers) ??
          DataTransferService(
            lifts: lifts,
            workouts: workouts,
            qualifiers: qualifiers,
            exportDirectory:
                exportDirectory ?? () async => Directory.systemTemp,
          ),
      cuePlayer: cues,
      wakelock: wakelock,
      appInfo: FakeAppInfo(version),
      videoShare: videoShare ?? FakeVideoShare(),
      videoFrames: videoFrames ?? FakeVideoFrames(),
      sessionClock: sessionClock,
    );
    return TestApp._(db, deps, cues, wakelock);
  }

  Future<void> close() => db.close();
}

/// Creates a [TestApp] (closed automatically after the test).
Future<TestApp> createTestApp(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  List<CameraDescription> cameras = const [],
  String? version,
  RecordingProcessor? recordingProcessor,
  Future<Directory> Function()? exportDirectory,
  DataTransferService Function(
    LiftRepository lifts,
    WorkoutRepository workouts,
    QualifierRepository qualifiers,
  )?
  dataTransfer,
  SessionClock Function()? sessionClock,
  VideoShareService? videoShare,
  VideoFrameService? videoFrames,
  Future<void> Function(TestApp app)? seed,
}) async {
  final app = await tester.runAsync(() async {
    final app = await TestApp.create(
      prefs: prefs,
      cameras: cameras,
      version: version,
      recordingProcessor: recordingProcessor,
      exportDirectory: exportDirectory,
      dataTransfer: dataTransfer,
      sessionClock: sessionClock,
      videoShare: videoShare,
      videoFrames: videoFrames,
    );
    await seed?.call(app);
    return app;
  });
  addTearDown(() => tester.runAsync(app!.close));
  return app!;
}

/// A tall phone so long lists are fully built.
void useTallScreen(WidgetTester tester, {double height = 4000}) {
  tester.view.physicalSize = Size(1200, height);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Pumps the whole app.
Future<void> pumpTestApp(WidgetTester tester, TestApp app) async {
  useTallScreen(tester);
  await tester.pumpWidget(WodRepLogApp(dependencies: app.deps));
  await settle(tester);
}

/// Pumps [home] with the app's theme, localizations and dependencies.
Future<void> pumpScreen(
  WidgetTester tester,
  TestApp app,
  Widget home, {
  Locale locale = const Locale('en'),
  bool settleAfter = true,
}) async {
  useTallScreen(tester);
  await tester.pumpWidget(
    AppScope(
      dependencies: app.deps,
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.theme,
        home: home,
      ),
    ),
  );
  if (settleAfter) await settle(tester);
}

/// A button that runs [onPressed] with a context below the navigator, for
/// opening sheets and dialogs under test.
class Launcher extends StatelessWidget {
  const Launcher(this.onPressed, {super.key});

  final Future<void> Function(BuildContext context) onPressed;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Builder(
          builder: (context) => TextButton(
            onPressed: () => onPressed(context),
            child: const Text('launch'),
          ),
        ),
      ),
    );
  }
}

/// Lets database work finish (it runs outside the fake clock), then settles.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 2; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
  }
}

/// Taps [finder] and settles, including pending database work.
Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await settle(tester);
}

/// Pumps frames, letting real async work (files, database) run in between,
/// until [finder] matches. Use instead of [settle] while a timer is ticking.
Future<void> pumpUntil(
  WidgetTester tester,
  Finder finder, {
  int maxTries = 100,
}) async {
  for (var i = 0; i < maxTries; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  throw TestFailure('Timed out waiting for $finder');
}

/// Loads the app's bundled fonts, so text is measured as on a phone instead
/// of with the test font's square glyphs. Call from `setUpAll`.
Future<void> loadAppFonts() async {
  const families = {
    'Barlow': [
      'Barlow-Regular',
      'Barlow-Medium',
      'Barlow-SemiBold',
      'Barlow-Bold',
    ],
    'BarlowCondensed': [
      'BarlowCondensed-SemiBold',
      'BarlowCondensed-Bold',
      'BarlowCondensed-ExtraBold',
    ],
  };
  for (final MapEntry(key: family, value: files) in families.entries) {
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}
