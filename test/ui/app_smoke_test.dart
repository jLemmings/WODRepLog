import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wodreplog/app.dart';
import 'package:wodreplog/app_scope.dart';
import 'package:wodreplog/data/repositories.dart';
import 'package:wodreplog/data/settings_controller.dart';
import 'package:wodreplog/domain/lift_stats.dart';
import 'package:wodreplog/services/data_transfer_service.dart';
import 'package:wodreplog/services/recording_processor.dart';

import '../support/test_database.dart';

void main() {
  late Database db;

  setUp(() async => db = await openTestDatabase());
  tearDown(() => db.close());

  Future<void> pumpApp(WidgetTester tester, AppDependencies deps) async {
    // A tall phone so the whole workout list is built.
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(WodRepLogApp(dependencies: deps));
    await tester.pumpAndSettle();
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    // Let the database query finish outside the fake clock.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
  }

  Future<AppDependencies> dependencies({
    Map<String, Object> prefs = const {},
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    final preferences = await SharedPreferences.getInstance();
    final lifts = LiftRepository(db);
    final workouts = WorkoutRepository(db);
    final qualifiers = QualifierRepository(db);
    return AppDependencies(
      settings: SettingsController(preferences),
      lifts: lifts,
      workouts: workouts,
      qualifiers: qualifiers,
      cameras: const [],
      recordingProcessor: RecordingProcessor(
        recordingsDirectory: () async => Directory.systemTemp,
      ),
      dataTransfer: DataTransferService(
        lifts: lifts,
        workouts: workouts,
        qualifiers: qualifiers,
        exportDirectory: () async => Directory.systemTemp,
      ),
    );
  }

  testWidgets('shows formats and switches tabs', (tester) async {
    final deps = await tester.runAsync(dependencies);
    await pumpApp(tester, deps!);

    expect(find.text('AMRAP'), findsOneWidget);
    expect(find.text('TABATA'), findsOneWidget);
    expect(find.text('FRAN'), findsOneWidget);

    await openTab(tester, 'History');
    expect(find.textContaining('No workouts logged yet'), findsOneWidget);

    // Stats is opt-in.
    expect(find.text('Stats'), findsNothing);
  });

  testWidgets('uses the saved language', (tester) async {
    final deps = await tester.runAsync(
      () => dependencies(prefs: {'languageCode': 'de'}),
    );
    await pumpApp(tester, deps!);
    expect(find.text('WAS STEHT HEUTE AN?'), findsOneWidget);
    expect(find.text('Verlauf'), findsOneWidget);
  });

  testWidgets('shows logged lifts in the stats tab', (tester) async {
    final deps = await tester.runAsync(() async {
      final deps = await dependencies(
        prefs: {'weightUnit': 'lb', 'showStats': true},
      );
      await deps.lifts.save(
        LiftEntry(
          id: '1',
          liftName: 'Back Squat',
          weight: 100,
          reps: 1,
          performedAt: DateTime(2026, 1, 2),
        ),
      );
      return deps;
    });
    await pumpApp(tester, deps!);
    await openTab(tester, 'Stats');

    expect(find.text('Back Squat'), findsWidgets);
    // 100 kg shown in pounds.
    expect(find.textContaining('220.46'), findsWidgets);
  });

  testWidgets('opens the setup screen and starts a timer', (tester) async {
    final deps = await tester.runAsync(dependencies);
    await pumpApp(tester, deps!);

    await tester.tap(find.text('AMRAP'));
    await tester.pumpAndSettle();
    expect(find.text('START TIMER'), findsOneWidget);

    await tester.tap(find.text('START TIMER'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('GET READY'), findsOneWidget);
    expect(find.byIcon(Icons.pause_rounded), findsNothing);
  });

  testWidgets('settings enable the stats tab and show the version', (
    tester,
  ) async {
    final deps = await tester.runAsync(dependencies);
    await pumpApp(tester, deps!);

    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    expect(find.text('App version'), findsOneWidget);

    await tester.tap(find.text('Stats tab'));
    await tester.pumpAndSettle();
    expect(deps.settings.showStats, isTrue);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await openTab(tester, 'Stats');
    expect(find.text('LIFT PROGRESS'), findsOneWidget);
  });

  testWidgets('logs a qualifier attempt and can hide the tab', (tester) async {
    final deps = await tester.runAsync(dependencies);
    await pumpApp(tester, deps!);

    await openTab(tester, 'Qualifiers');
    expect(find.textContaining('No qualifier workouts yet'), findsOneWidget);

    await tester.tap(find.byTooltip('Log attempt').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('qualifier-event')),
      'Open 2026',
    );
    await tester.enterText(
      find.byKey(const ValueKey('qualifier-workout')),
      '26.1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('qualifier-time')),
      '8:42',
    );
    await tester.tap(find.text('Save attempt'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    final saved = await tester.runAsync(deps.qualifiers.all);
    expect(saved!.single.timeSeconds, 522);
    expect(find.text('OPEN 2026'), findsOneWidget);
    expect(find.text('26.1'), findsOneWidget);
    expect(find.text('08:42'), findsOneWidget);

    await deps.settings.setShowQualifiers(false);
    await tester.pumpAndSettle();
    expect(find.text('Qualifiers'), findsNothing);
  });

  testWidgets('records a qualifier attempt from the qualifiers tab', (
    tester,
  ) async {
    final deps = await tester.runAsync(dependencies);
    await pumpApp(tester, deps!);
    await openTab(tester, 'Qualifiers');

    await tester.tap(find.text('Record attempt'));
    await tester.pumpAndSettle();
    // Qualifier mode: event, workout and division instead of a preset name.
    expect(find.text('RECORD ATTEMPT'), findsOneWidget);
    expect(find.byTooltip('Save workout'), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('setup-qualifier-event')),
      'Open 2026',
    );
    await tester.enterText(
      find.byKey(const ValueKey('setup-qualifier-workout')),
      '26.2',
    );
    await tester.tap(find.text('Scaled'));
    await tester.pumpAndSettle();

    // No camera in tests, so the timer runs without recording.
    await tester.tap(find.text('START TIMER'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('26.2 · SCALED'), findsOneWidget);
  });
}
