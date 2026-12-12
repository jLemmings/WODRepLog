import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wodreplog/domain/lift_stats.dart';
import 'package:wodreplog/domain/overlay_lines.dart';
import 'package:wodreplog/domain/qualifiers.dart';
import 'package:wodreplog/domain/workout_models.dart';
import 'package:wodreplog/domain/workout_timer.dart';
import 'package:wodreplog/ui/history/history_tab.dart';
import 'package:wodreplog/ui/qualifiers/qualifiers_tab.dart';
import 'package:wodreplog/ui/settings/settings_screen.dart';
import 'package:wodreplog/ui/stats/stats_tab.dart';
import 'package:wodreplog/ui/stats/strength_tools_screen.dart';
import 'package:wodreplog/ui/workout/overlay_panel.dart';
import 'package:wodreplog/ui/workout/workout_setup_screen.dart';
import 'package:wodreplog/ui/workout/workout_tab.dart';

import '../support/test_app.dart';

/// Every screen, with realistic data, on small phones in both languages:
/// overflow errors fail the test.
void main() {
  setUpAll(loadAppFonts);

  final lifts = [
    for (var i = 0; i < 6; i++)
      LiftEntry(
        id: 'l$i',
        liftName: i.isEven ? 'Snatch-Grip Romanian Deadlift' : 'Back Squat',
        weight: 100.0 + i * 7.5,
        reps: i + 1,
        performedAt: DateTime(2025, 12, 1 + i),
        notes: i == 2 ? 'Long note about the setup, belt and knee sleeves' : '',
      ),
  ];
  final results = [
    WorkoutResult(
      id: 'w1',
      name: 'A very long benchmark workout name for testing',
      configuration: WorkoutTimerConfiguration.tabata(
        rounds: 8,
        workSeconds: 20,
        restSeconds: 10,
      ),
      performedAt: DateTime(2025, 12, 3),
      elapsedSeconds: 230,
      reps: 120,
      notes: 'Notes that go on for a while to see how they wrap in the row',
      videoSaved: true,
    ),
    WorkoutResult(
      id: 'w2',
      name: 'Cindy',
      configuration: WorkoutTimerConfiguration.amrap(totalSeconds: 1200),
      performedAt: DateTime(2025, 11, 30),
      elapsedSeconds: 1200,
      rounds: 22,
      reps: 14,
    ),
  ];
  final qualifiers = [
    QualifierEntry(
      id: 'q1',
      event: 'CrossFit Games Semifinal Online Qualifier',
      workout: 'Event 4 – Long workout name',
      division: QualifierDivision.foundations,
      scoreType: QualifierScoreType.time,
      performedAt: DateTime(2026, 3, 1),
      reps: 245,
      tiebreakSeconds: 754,
      submitted: true,
      videoSaved: true,
      notes: 'Rowing felt slow, legs were cooked after the wall balls',
    ),
    QualifierEntry(
      id: 'q2',
      event: 'CrossFit Games Semifinal Online Qualifier',
      workout: 'Event 4 – Long workout name',
      division: QualifierDivision.foundations,
      scoreType: QualifierScoreType.time,
      performedAt: DateTime(2026, 3, 4),
      timeSeconds: 1199,
      submitted: true,
    ),
  ];

  Future<void> seed(TestApp app) async {
    await app.lifts.saveAll(lifts);
    await app.workouts.saveResults(results);
    await app.qualifiers.saveAll(qualifiers);
    await app.workouts.savePreset(
      WorkoutPreset(
        id: 'p1',
        name: 'Saved workout with a long descriptive name',
        description: '',
        configuration: WorkoutTimerConfiguration.emom(
          rounds: 30,
          intervalSeconds: 90,
        ),
      ),
    );
  }

  final screens = <String, Widget Function()>{
    'workout': () => const Scaffold(body: WorkoutTab()),
    'history': () => const Scaffold(body: HistoryTab()),
    'stats': () => const Scaffold(body: StatsTab()),
    'qualifiers': () => const Scaffold(body: QualifiersTab()),
    'settings': SettingsScreen.new,
    'tabata setup': () => WorkoutSetupScreen(
      initialConfiguration: WorkoutTimerConfiguration.tabata(
        rounds: 8,
        workSeconds: 20,
        restSeconds: 10,
      ),
    ),
    'qualifier setup': () => WorkoutSetupScreen(
      initialConfiguration: WorkoutTimerConfiguration.forTime(
        totalSeconds: 900,
      ),
      qualifier: qualifiers.first.asTemplate(),
    ),
    'strength tools': () => StrengthToolsScreen(
      liftName: 'Snatch-Grip Romanian Deadlift',
      entries: lifts,
    ),
  };

  const sizes = {'small phone': Size(320, 640), 'phone': Size(360, 780)};

  for (final MapEntry(key: screen, value: build) in screens.entries) {
    for (final MapEntry(key: sizeName, value: size) in sizes.entries) {
      for (final language in ['en', 'de']) {
        for (final unit in ['kg', 'lb']) {
          testWidgets('$screen fits a $sizeName ($language, $unit)', (
            tester,
          ) async {
            final app = await createTestApp(
              tester,
              prefs: {'weightUnit': unit, 'showStats': true},
              seed: seed,
            );
            await pumpScreen(tester, app, build(), locale: Locale(language));
            tester.view.physicalSize = size * 3;
            tester.view.devicePixelRatio = 3;
            await settle(tester);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  }

  group('overlay panel', () {
    Future<void> pumpPanel(
      WidgetTester tester,
      List<OverlayLine> lines, {
      double width = 400,
    }) async {
      final app = await createTestApp(tester);
      await pumpScreen(
        tester,
        app,
        Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              height: 600,
              child: OverlayPanel(
                alignment: Alignment.bottomRight,
                lines: lines,
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('draws nothing without lines', (tester) async {
      await pumpPanel(tester, const []);
      expect(find.byType(DecoratedBox), findsNothing);
    });

    testWidgets('shows labels in capitals above their values', (tester) async {
      await pumpPanel(tester, const [
        OverlayLine('Athlete', 'Sam'),
        OverlayLine('Workout', '26.1 · Rx'),
      ]);
      expect(find.text('ATHLETE'), findsOneWidget);
      expect(find.text('Sam'), findsOneWidget);
      expect(find.text('26.1 · Rx'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('ATHLETE')).dy,
        lessThan(tester.getTopLeft(find.text('Sam')).dy),
      );
    });

    testWidgets('stays narrow: 40% of the width, at most 220', (tester) async {
      const lines = [OverlayLine('Event', 'A very long event name indeed')];
      await pumpPanel(tester, lines, width: 300);
      expect(tester.getSize(find.byType(DecoratedBox).last).width, 120);

      await pumpPanel(tester, lines, width: 1000);
      // A tablet-wide screen, so the 1000 wide box is not squeezed.
      tester.view.physicalSize = const Size(3600, 2400);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(DecoratedBox).last).width, 220);
      expect(tester.takeException(), isNull);
    });
  });
}
