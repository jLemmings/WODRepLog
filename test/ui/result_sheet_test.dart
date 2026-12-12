import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wodreplog/application/workout_session_controller.dart';
import 'package:wodreplog/domain/workout_models.dart';
import 'package:wodreplog/domain/workout_timer.dart';
import 'package:wodreplog/ui/workout/result_sheet.dart';
import 'package:wodreplog/ui/workout/workout_labels.dart';

import '../support/test_app.dart';

class FakeClock implements SessionClock {
  @override
  Duration now = Duration.zero;
}

void main() {
  group('resultFromSession', () {
    WorkoutSessionController finishedAfter(
      WorkoutTimerConfiguration config,
      int seconds, {
      int rounds = 0,
    }) {
      final clock = FakeClock();
      final controller = WorkoutSessionController(
        configuration: config,
        countdownSeconds: 0,
        clock: clock,
        tickInterval: null,
      )..start();
      for (var i = 0; i < rounds; i++) {
        controller.addRound();
      }
      clock.now = Duration(seconds: seconds);
      controller.update();
      controller.finish();
      return controller;
    }

    SessionSetup setup(WorkoutTimerConfiguration config) =>
        SessionSetup(name: 'Fran', configuration: config, countdownSeconds: 0);

    test('For Time before the cap records the finish time', () {
      final config = WorkoutTimerConfiguration.forTime(totalSeconds: 600);
      final result = resultFromSession(
        setup: setup(config),
        controller: finishedAfter(config, 272),
        videoSaved: true,
      );
      expect(result.name, 'Fran');
      expect(result.finishSeconds, 272);
      expect(result.elapsedSeconds, 272);
      expect(result.rounds, isNull);
      expect(result.videoSaved, isTrue);
      expect(result.id, isNotEmpty);
    });

    test('For Time at the cap is capped', () {
      final config = WorkoutTimerConfiguration.forTime(totalSeconds: 600);
      final result = resultFromSession(
        setup: setup(config),
        controller: finishedAfter(config, 700),
      );
      expect(result.finishSeconds, isNull);
      expect(result.elapsedSeconds, 600);
    });

    test('AMRAP keeps the counted rounds', () {
      final config = WorkoutTimerConfiguration.amrap(totalSeconds: 600);
      final result = resultFromSession(
        setup: setup(config),
        controller: finishedAfter(config, 600, rounds: 7),
      );
      expect(result.rounds, 7);
      expect(result.reps, 0);
      expect(result.finishSeconds, isNull);
    });

    test('EMOM has no score fields', () {
      final config = WorkoutTimerConfiguration.emom(
        rounds: 5,
        intervalSeconds: 60,
      );
      final result = resultFromSession(
        setup: setup(config),
        controller: finishedAfter(config, 300),
      );
      expect(result.rounds, isNull);
      expect(result.reps, isNull);
      expect(result.finishSeconds, isNull);
    });
  });

  test('parseDuration accepts mm:ss, h:mm:ss and seconds', () {
    expect(parseDuration('07:32'), 452);
    expect(parseDuration(' 7:32 '), 452);
    expect(parseDuration('1:02:03'), 3723);
    expect(parseDuration('95'), 95);
    expect(parseDuration(''), isNull);
    expect(parseDuration('7:xx'), isNull);
    expect(parseDuration('-1:00'), isNull);
    expect(parseDuration('1:2:3:4'), isNull);
  });

  group('result sheet', () {
    WorkoutResult result(
      WorkoutTimerConfiguration config, {
      int? finish,
      int? rounds,
      int? reps,
      String notes = '',
    }) => WorkoutResult(
      id: 'r1',
      name: 'Fran',
      configuration: config,
      performedAt: DateTime(2026, 3, 1),
      elapsedSeconds: finish ?? config.totalWorkoutSeconds,
      finishSeconds: finish,
      rounds: rounds,
      reps: reps,
      notes: notes,
    );

    Future<WorkoutResult? Function()> open(
      WidgetTester tester,
      WorkoutResult initial, {
      bool isEditing = false,
    }) async {
      final app = await createTestApp(tester);
      WorkoutResult? saved;
      await pumpScreen(
        tester,
        app,
        Launcher((context) async {
          saved = await showResultSheet(context, initial, isEditing: isEditing);
        }),
      );
      await tester.tap(find.text('launch'));
      await tester.pumpAndSettle();
      return () => saved;
    }

    Finder field(String label) => find.widgetWithText(TextFormField, label);

    testWidgets('confirms a For Time score and notes', (tester) async {
      final saved = await open(
        tester,
        result(
          WorkoutTimerConfiguration.forTime(totalSeconds: 600),
          finish: 272,
        ),
      );
      expect(find.text('Save result'), findsOneWidget);
      expect(find.text('For Time · 10:00 cap'), findsOneWidget);

      await tester.enterText(field('Finish time (mm:ss)'), '4:10');
      await tester.enterText(field('Notes'), '  Scaled pull-ups ');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(saved()!.finishSeconds, 250);
      expect(saved()!.notes, 'Scaled pull-ups');
      expect(saved()!.id, 'r1');
    });

    testWidgets('rejects an invalid time', (tester) async {
      final saved = await open(
        tester,
        result(
          WorkoutTimerConfiguration.forTime(totalSeconds: 600),
          finish: 272,
        ),
      );
      await tester.enterText(field('Finish time (mm:ss)'), 'soon');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a time like 07:32'), findsOneWidget);
      expect(saved(), isNull);
    });

    testWidgets('marking a For Time result as capped clears the time', (
      tester,
    ) async {
      final saved = await open(
        tester,
        result(
          WorkoutTimerConfiguration.forTime(totalSeconds: 600),
          finish: 272,
        ),
      );
      await tester.tap(find.text('Hit the time cap'));
      await tester.pumpAndSettle();
      expect(field('Finish time (mm:ss)'), findsNothing);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved()!.finishSeconds, isNull);
    });

    testWidgets('a capped result starts with the switch on', (tester) async {
      await open(
        tester,
        result(WorkoutTimerConfiguration.forTime(totalSeconds: 600)),
      );
      final toggle = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(toggle.value, isTrue);
    });

    testWidgets('AMRAP rounds and extra reps', (tester) async {
      final saved = await open(
        tester,
        result(
          WorkoutTimerConfiguration.amrap(totalSeconds: 1200),
          rounds: 5,
          reps: 0,
        ),
        isEditing: true,
      );
      expect(find.text('Edit result'), findsOneWidget);
      expect(find.byType(SwitchListTile), findsNothing);

      await tester.enterText(field('Rounds'), '6');
      await tester.enterText(field('Extra reps'), '12');
      // Digits only.
      await tester.enterText(field('Workout name'), 'Cindy');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(saved()!.rounds, 6);
      expect(saved()!.reps, 12);
      expect(saved()!.name, 'Cindy');
    });

    testWidgets('an empty name keeps the original one', (tester) async {
      final saved = await open(
        tester,
        result(WorkoutTimerConfiguration.amrap(totalSeconds: 600), rounds: 1),
      );
      await tester.enterText(field('Workout name'), '   ');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved()!.name, 'Fran');
    });

    testWidgets('dismissing the sheet saves nothing', (tester) async {
      final saved = await open(
        tester,
        result(WorkoutTimerConfiguration.amrap(totalSeconds: 600), rounds: 1),
      );
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Save result'), findsNothing);
      expect(saved(), isNull);
    });
  });
}
