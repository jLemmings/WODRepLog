import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wodreplog/domain/qualifiers.dart';
import 'package:wodreplog/domain/timer_cues.dart';
import 'package:wodreplog/domain/workout_timer.dart';
import 'package:wodreplog/ui/workout/workout_labels.dart';
import 'package:wodreplog/ui/workout/workout_run_screen.dart';

import '../support/test_app.dart';

void main() {
  SessionSetup setup(
    WorkoutTimerConfiguration? config, {
    int countdown = 0,
    QualifierEntry? qualifier,
  }) => SessionSetup(
    name: 'Cindy',
    configuration: config,
    countdownSeconds: countdown,
    qualifier: qualifier,
  );

  final amrap = WorkoutTimerConfiguration.amrap(totalSeconds: 1200);

  /// Opens the run screen on top of a home page, so leaving can be tested.
  Future<TestApp> open(WidgetTester tester, SessionSetup setup) async {
    final app = await createTestApp(tester);
    await pumpScreen(
      tester,
      app,
      Launcher((context) async {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) => WorkoutRunScreen(setup: setup),
          ),
        );
      }),
    );
    await tester.tap(find.text('launch'));
    // The session ticks, so frames never settle: pump past the transition.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return app;
  }

  Future<void> leaveScreen(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Leave'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('keeps the screen on and starts with the go cue', (tester) async {
    final app = await open(tester, setup(amrap));

    expect(find.text('CINDY · 20:00'), findsOneWidget);
    expect(app.wakelock.enabled, isTrue);
    expect(app.cues.played, contains(TimerCue.go));
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('End'), findsOneWidget);
  });

  testWidgets('a countdown can be reset', (tester) async {
    await open(tester, setup(amrap, countdown: 10));

    expect(find.text('GET READY'), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);
    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(find.text('GET READY'), findsOneWidget);
  });

  testWidgets('pause and resume', (tester) async {
    await open(tester, setup(amrap));

    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('PAUSED'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);

    await tester.tap(find.text('Resume'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
  });

  testWidgets('leaving a running workout asks first', (tester) async {
    final app = await open(tester, setup(amrap));

    await leaveScreen(tester);
    expect(
      find.text('The workout is still running. Leave and discard it?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(WorkoutRunScreen), findsOneWidget);

    await leaveScreen(tester);
    await tester.tap(find.text('Leave').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(WorkoutRunScreen), findsNothing);
    expect(app.wakelock.enabled, isFalse);
    expect(app.cues.stops, greaterThan(0));
  });

  testWidgets('a finished workout leaves without asking', (tester) async {
    await open(tester, setup(amrap));
    await tester.tap(find.text('End'));
    await tester.pump();

    await leaveScreen(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(WorkoutRunScreen), findsNothing);
  });

  testWidgets('ending a workout saves the result', (tester) async {
    final app = await open(tester, setup(amrap));

    await tester.tap(find.text('+ ROUND'));
    await tester.tap(find.text('+ ROUND'));
    await tester.tap(find.text('+ ROUND'));
    await tester.pump();
    await tester.tap(find.text('End'));
    await tester.pump();
    expect(find.text('COMPLETE'), findsOneWidget);

    await tester.tap(find.text('Save result'));
    await tester.pumpAndSettle();
    // The sheet is prefilled with the counted rounds.
    expect(find.widgetWithText(TextFormField, '3'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Extra reps'),
      '9',
    );
    await tester.tap(find.text('Save'));
    await pumpUntil(tester, find.text('Result saved'));
    await tester.pump(const Duration(milliseconds: 500));

    final results = await tester.runAsync(app.workouts.results);
    expect(results!.single.name, 'Cindy');
    expect(results.single.rounds, 3);
    expect(results.single.reps, 9);
    // Saved once: the button turns into "Done".
    expect(find.text('Save result'), findsNothing);
    // Wait for the snackbar to clear the button.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutRunScreen), findsNothing);
  });

  testWidgets('a dismissed result sheet keeps the save button', (tester) async {
    final app = await open(tester, setup(amrap));
    await tester.tap(find.text('End'));
    await tester.pump();
    await tester.tap(find.text('Save result'));
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Save result'), findsOneWidget);
    expect(await tester.runAsync(app.workouts.results), isEmpty);
  });

  testWidgets('restart runs the same workout again', (tester) async {
    await open(tester, setup(amrap));
    await tester.tap(find.text('+ ROUND'));
    await tester.tap(find.text('End'));
    await tester.pump();

    await tester.tap(find.text('Restart'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('0'), findsOneWidget, reason: 'rounds are reset');
  });

  testWidgets('a qualifier session saves an attempt', (tester) async {
    final app = await open(
      tester,
      setup(
        WorkoutTimerConfiguration.forTime(totalSeconds: 900),
        qualifier: QualifierEntry(
          id: '',
          event: 'Open 2026',
          workout: '26.1',
          division: QualifierDivision.scaled,
          scoreType: QualifierScoreType.time,
          performedAt: DateTime(2026, 2, 27),
        ),
      ),
    );
    await tester.tap(find.text('FINISH'));
    await tester.pump();
    await tester.tap(find.text('Save result'));
    await pumpUntil(tester, find.text('LOG ATTEMPT'));
    await tester.pump(const Duration(milliseconds: 500));

    // The session took no real time, so it opens as capped: switch that off
    // and fill in the finish time.
    await tester.ensureVisible(find.text('Hit the time cap'));
    await tester.pump();
    await tester.tap(find.text('Hit the time cap'));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('qualifier-time')),
      '9:15',
    );
    await tester.tap(find.text('Save attempt'));
    await pumpUntil(tester, find.text('Attempt saved'));
    await tester.pump(const Duration(milliseconds: 500));

    final attempt = (await tester.runAsync(app.qualifiers.all))!.single;
    expect(attempt.event, 'Open 2026');
    expect(attempt.workout, '26.1');
    expect(attempt.division, QualifierDivision.scaled);
    expect(attempt.timeSeconds, 555);
    expect(attempt.videoSaved, isFalse);
    expect(await tester.runAsync(app.workouts.results), isEmpty);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('a session without a timer only offers done', (tester) async {
    await open(tester, setup(null));
    expect(find.text('CINDY'), findsOneWidget);
    await tester.tap(find.text('End'));
    await tester.pump();
    expect(find.text('Save result'), findsNothing);
    expect(find.text('Done'), findsOneWidget);
  });
}
