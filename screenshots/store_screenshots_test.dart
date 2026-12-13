// Store screenshots for Google Play, rendered headless with demo data.
//
//   flutter test screenshots/
//
// Writes PNGs for phones, 7" and 10" tablets (all 9:16, within Play's size
// limits) to distribution/metadata/<locale>/images/<device>Screenshots/, the
// folder layout fastlane supply uploads from. Put a photo
// at screenshots/camera_background.jpg to show it behind the recorder overlay.
// Lives outside test/, so a plain `flutter test` does not run it.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wodreplog/app.dart';
import 'package:wodreplog/application/workout_session_controller.dart';
import 'package:wodreplog/domain/lift_stats.dart';
import 'package:wodreplog/domain/qualifiers.dart';
import 'package:wodreplog/domain/workout_models.dart';
import 'package:wodreplog/domain/workout_timer.dart';
import 'package:wodreplog/l10n/app_localizations.dart';
import 'package:wodreplog/ui/workout/recorder_screen.dart';
import 'package:wodreplog/ui/workout/workout_labels.dart';
import 'package:wodreplog/ui/workout/workout_run_screen.dart';

import '../test/support/fake_camera.dart';
import '../test/support/test_app.dart';

/// Play Store locale folder → app language.
const _locales = {'en-US': 'en', 'de-DE': 'de'};

/// A screen to render: its size in pixels and its density.
typedef _Device = ({Size size, double pixelRatio});

/// Folder name → device. Logical sizes match common devices of each class.
const Map<String, _Device> _devices = {
  // 411 x 731 logical, a typical phone.
  'phoneScreenshots': (size: Size(1080, 1920), pixelRatio: 2.625),
  // 600 x 1067 logical, a 7" tablet.
  'sevenInchScreenshots': (size: Size(1080, 1920), pixelRatio: 1.8),
  // 800 x 1422 logical, a 10" tablet (Play wants at least 1080 px a side).
  'tenInchScreenshots': (size: Size(1440, 2560), pixelRatio: 1.8),
};

const _cameraBackground = 'screenshots/camera_background.jpg';
final _shotKey = GlobalKey();

/// A session clock the test moves by hand, to show a timer mid-workout.
class _ManualClock implements SessionClock {
  @override
  Duration now = Duration.zero;
}

/// The fake camera, with a photo (or a dark gym-like gradient) as preview.
class _ScreenshotCamera extends FakeCameraPlatform {
  _ScreenshotCamera({required super.recordingsDirectory});

  @override
  Widget buildPreview(int cameraId) {
    final photo = File(_cameraBackground);
    if (photo.existsSync()) {
      return Image.file(photo, fit: BoxFit.cover);
    }
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4A4740), Color(0xFF26241F), Color(0xFF12110E)],
        ),
      ),
    );
  }
}

void main() {
  setUpAll(() async {
    // Hide Flutter's red "DEBUG" ribbon in the corner.
    WidgetsApp.debugAllowBannerOverride = false;
    await _loadAllFonts();
  });
  tearDownAll(() => WidgetsApp.debugAllowBannerOverride = true);

  for (final MapEntry(key: locale, value: lang) in _locales.entries) {
    for (final MapEntry(key: deviceFolder, value: device) in _devices.entries) {
      _screens(
        folder: '$locale/images/$deviceFolder',
        lang: lang,
        device: device,
      );
    }
  }
}

/// Registers one screenshot test per screen for [lang] on [device].
void _screens({
  required String folder,
  required String lang,
  required _Device device,
}) {
  final l10n = lookupAppLocalizations(Locale(lang));

  /// Runs [body], then saves the screen as [name].png in [folder].
  void shot(String name, Future<void> Function(WidgetTester tester) body) =>
      _shot('$folder/$name', device, body);

  Future<(TestApp, _ManualClock)> openApp(
    WidgetTester tester, {
    List<CameraDescription> cameras = const [],
  }) async {
    final clock = _ManualClock();
    final app = await createTestApp(
      tester,
      prefs: {'languageCode': lang, 'showStats': true},
      cameras: cameras,
      sessionClock: () => clock,
      seed: _seedDemoData,
    );
    tester.view.physicalSize = device.size;
    tester.view.devicePixelRatio = device.pixelRatio;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _shotKey,
        child: WodRepLogApp(dependencies: app.deps),
      ),
    );
    await settle(tester);
    return (app, clock);
  }

  /// Matches a label whatever its case (some buttons show it in capitals).
  Finder label(String text) => find.textContaining(
    RegExp('^${RegExp.escape(text)}\$', caseSensitive: false),
  );

  Future<void> openTab(WidgetTester tester, String tab) =>
      tapAndSettle(tester, find.text(tab).last);

  Future<void> push(WidgetTester tester, Widget screen) async {
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => screen)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  shot('01_workouts', (tester) async {
    await openApp(tester);
  });

  shot('02_timer', (tester) async {
    final (_, clock) = await openApp(tester);
    await push(
      tester,
      WorkoutRunScreen(
        setup: SessionSetup(
          name: 'Cindy',
          configuration: WorkoutTimerConfiguration.amrap(totalSeconds: 1200),
          countdownSeconds: 0,
        ),
      ),
    );
    clock.now = const Duration(minutes: 7, seconds: 26);
    for (var i = 0; i < 6; i++) {
      await tester.tap(label('+ ${l10n.round}'));
      await tester.pump(const Duration(milliseconds: 150));
    }
    await tester.pump(const Duration(milliseconds: 300));
  });

  shot('03_recorder', (tester) async {
    final temp = Directory.systemTemp.createTempSync('wodreplog_shots');
    final original = CameraPlatform.instance;
    CameraPlatform.instance = _ScreenshotCamera(recordingsDirectory: temp);
    addTearDown(() {
      CameraPlatform.instance = original;
      temp.deleteSync(recursive: true);
    });

    final (_, clock) = await openApp(tester, cameras: const [backCamera]);
    await push(
      tester,
      RecorderScreen(
        setup: SessionSetup(
          name: 'Fran',
          configuration: WorkoutTimerConfiguration.forTime(
            totalSeconds: 600,
          ),
          countdownSeconds: 0,
          athleteName: 'Alex',
          eventName: 'Garage Games',
        ),
      ),
    );
    await settle(tester);
    await tester.tap(label(l10n.start));
    await tester.pump();
    clock.now = const Duration(minutes: 3, seconds: 27);
    await tester.pump(const Duration(milliseconds: 300));
  });

  shot('04_history', (tester) async {
    await openApp(tester);
    await openTab(tester, l10n.tabHistory);
  });

  shot('05_stats', (tester) async {
    await openApp(tester);
    await openTab(tester, l10n.tabStats);
  });

  shot('06_qualifiers', (tester) async {
    await openApp(tester);
    await openTab(tester, l10n.tabQualifiers);
  });
}

/// Runs [body], then saves the screen as distribution/metadata/[name].png.
void _shot(
  String name,
  _Device device,
  Future<void> Function(WidgetTester tester) body,
) {
  testWidgets(name, (tester) async {
    // Tests draw without shadows by default; screenshots should look real.
    debugDisableShadows = false;
    try {
      await body(tester);
      await _precacheImages(tester);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(_shotKey),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: device.pixelRatio);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        File('distribution/metadata/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
    } finally {
      debugDisableShadows = true;
    }
  });
}

/// Decodes every image on screen; tests otherwise capture them blank.
Future<void> _precacheImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pump();
}

/// Loads every font the app bundles (Barlow, Material and Cupertino icons),
/// from the same FontManifest.json the app reads at runtime. Tests otherwise
/// draw text and icons with placeholder boxes.
Future<void> _loadAllFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final entry in manifest.cast<Map>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List).cast<Map>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// A few months of training, so every screen has something to show.
Future<void> _seedDemoData(TestApp app) async {
  final now = DateTime.now();
  DateTime daysAgo(int days, [int hour = 18]) =>
      DateTime(now.year, now.month, now.day - days, hour);

  // Lifts: 16 weeks of steady progress, newest PR last.
  const lifts = {
    // name: (start kg, end kg, reps)
    'Back Squat': (100.0, 127.5, 1),
    'Deadlift': (140.0, 170.0, 1),
    'Clean & Jerk': (80.0, 97.5, 1),
    'Snatch': (62.5, 75.0, 1),
    'Strict Press': (50.0, 60.0, 3),
  };
  var id = 0;
  final liftEntries = <LiftEntry>[];
  for (final MapEntry(key: name, value: (start, end, reps)) in lifts.entries) {
    for (var week = 0; week <= 16; week++) {
      // Not every week is a PR: hold or dip a little now and then.
      final wobble = const [0.0, -2.5, 0.0, 2.5, -2.5][week % 5];
      final raw = start + (end - start) * week / 16 + (week == 16 ? 0 : wobble);
      final weight = (raw / 2.5).round() * 2.5;
      liftEntries.add(
        LiftEntry(
          id: 'lift-${id++}',
          liftName: name,
          weight: weight,
          reps: reps,
          performedAt: daysAgo((16 - week) * 7 + name.length % 3),
        ),
      );
    }
  }
  await app.lifts.saveAll(liftEntries);

  // Workout history: the last few weeks.
  final fran = WorkoutTimerConfiguration.forTime(totalSeconds: 600);
  final grace = WorkoutTimerConfiguration.forTime(totalSeconds: 600);
  final cindy = WorkoutTimerConfiguration.amrap(totalSeconds: 1200);
  final chelsea = WorkoutTimerConfiguration.emom(
    intervalSeconds: 60,
    rounds: 30,
  );
  final tabata = WorkoutTimerConfiguration.tabata(
    workSeconds: 20,
    restSeconds: 10,
    rounds: 8,
  );
  await app.workouts.saveResults([
    WorkoutResult(
      id: 'w1',
      name: 'Fran',
      configuration: fran,
      performedAt: daysAgo(1),
      elapsedSeconds: 252,
      finishSeconds: 252,
      videoSaved: true,
    ),
    WorkoutResult(
      id: 'w2',
      name: 'Cindy',
      configuration: cindy,
      performedAt: daysAgo(3),
      elapsedSeconds: 1200,
      rounds: 18,
      reps: 7,
    ),
    WorkoutResult(
      id: 'w3',
      name: 'Classic Tabata',
      configuration: tabata,
      performedAt: daysAgo(5, 7),
      elapsedSeconds: 240,
    ),
    WorkoutResult(
      id: 'w4',
      name: 'Grace',
      configuration: grace,
      performedAt: daysAgo(8),
      elapsedSeconds: 185,
      finishSeconds: 185,
      videoSaved: true,
    ),
    WorkoutResult(
      id: 'w5',
      name: 'Chelsea',
      configuration: chelsea,
      performedAt: daysAgo(10),
      elapsedSeconds: 1800,
    ),
    WorkoutResult(
      id: 'w6',
      name: 'Cindy',
      configuration: cindy,
      performedAt: daysAgo(24),
      elapsedSeconds: 1200,
      rounds: 17,
      reps: 2,
    ),
    WorkoutResult(
      id: 'w7',
      name: 'Fran',
      configuration: fran,
      performedAt: daysAgo(31),
      elapsedSeconds: 281,
      finishSeconds: 281,
    ),
  ]);

  // Qualifiers: one Open season, with a retest.
  await app.qualifiers.saveAll([
    QualifierEntry(
      id: 'q1',
      event: 'Open 2026',
      workout: '26.1',
      division: QualifierDivision.rx,
      scoreType: QualifierScoreType.reps,
      performedAt: daysAgo(20),
      reps: 187,
      submitted: true,
      videoSaved: true,
    ),
    QualifierEntry(
      id: 'q2',
      event: 'Open 2026',
      workout: '26.1',
      division: QualifierDivision.rx,
      scoreType: QualifierScoreType.reps,
      performedAt: daysAgo(23),
      reps: 172,
    ),
    QualifierEntry(
      id: 'q3',
      event: 'Open 2026',
      workout: '26.2',
      division: QualifierDivision.rx,
      scoreType: QualifierScoreType.time,
      performedAt: daysAgo(13),
      timeSeconds: 581,
      tiebreakSeconds: 402,
      submitted: true,
      videoSaved: true,
    ),
    QualifierEntry(
      id: 'q4',
      event: 'Open 2026',
      workout: '26.3',
      division: QualifierDivision.rx,
      scoreType: QualifierScoreType.load,
      performedAt: daysAgo(6),
      loadKg: 102.5,
      submitted: true,
    ),
  ]);
}
