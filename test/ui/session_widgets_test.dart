import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wodreplog/application/workout_session_controller.dart';
import 'package:wodreplog/domain/workout_timer.dart';
import 'package:wodreplog/ui/workout/session_widgets.dart';

import '../support/test_app.dart';

class FakeClock implements SessionClock {
  @override
  Duration now = Duration.zero;
}

void main() {
  late FakeClock clock;

  setUp(() => clock = FakeClock());

  WorkoutSessionController session(
    WorkoutTimerConfiguration? config, {
    int countdown = 0,
  }) {
    final controller = WorkoutSessionController(
      configuration: config,
      countdownSeconds: countdown,
      clock: clock,
      tickInterval: null,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  void advance(WorkoutSessionController controller, int seconds) {
    clock.now += Duration(seconds: seconds);
    controller.update();
  }

  Future<void> pumpDisplay(
    WidgetTester tester,
    WorkoutSessionController controller, {
    bool compact = false,
  }) async {
    final app = await createTestApp(tester);
    await pumpScreen(
      tester,
      app,
      Scaffold(
        body: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => ListView(
            children: [
              SessionDisplay(controller: controller),
              ScoreControls(controller: controller, compact: compact),
            ],
          ),
        ),
      ),
    );
  }

  group('SessionDisplay', () {
    testWidgets('shows the start countdown', (tester) async {
      final controller = session(
        WorkoutTimerConfiguration.amrap(totalSeconds: 600),
        countdown: 10,
      )..start();
      await pumpDisplay(tester, controller);

      expect(find.text('GET READY'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);

      advance(controller, 3);
      await tester.pump();
      expect(find.text('7'), findsOneWidget);
    });

    testWidgets('AMRAP counts down the remaining time', (tester) async {
      final controller = session(
        WorkoutTimerConfiguration.amrap(totalSeconds: 600),
      )..start();
      await pumpDisplay(tester, controller);
      advance(controller, 75);
      await tester.pump();

      expect(find.text('REMAINING'), findsOneWidget);
      expect(find.text('08:45'), findsOneWidget);
      expect(find.text('01:15 elapsed'), findsOneWidget);
    });

    testWidgets('For Time counts up towards the cap', (tester) async {
      final controller = session(
        WorkoutTimerConfiguration.forTime(totalSeconds: 600),
      )..start();
      await pumpDisplay(tester, controller);
      advance(controller, 90);
      await tester.pump();

      expect(find.text('ELAPSED'), findsOneWidget);
      expect(find.text('01:30'), findsOneWidget);
      expect(find.text('10:00 cap'), findsOneWidget);
      expect(find.text('08:30 remaining'), findsOneWidget);
    });

    testWidgets('EMOM shows the round', (tester) async {
      final controller = session(
        WorkoutTimerConfiguration.emom(rounds: 10, intervalSeconds: 60),
      )..start();
      await pumpDisplay(tester, controller);
      advance(controller, 130);
      await tester.pump();

      expect(find.text('NEXT START · ROUND 3/10'), findsOneWidget);
      expect(find.text('00:50'), findsOneWidget);
    });

    testWidgets('Tabata labels work and rest phases', (tester) async {
      final controller = session(
        WorkoutTimerConfiguration.tabata(
          rounds: 8,
          workSeconds: 20,
          restSeconds: 10,
        ),
      )..start();
      await pumpDisplay(tester, controller);
      advance(controller, 5);
      await tester.pump();
      expect(find.text('WORK · ROUND 1/8'), findsOneWidget);

      advance(controller, 20);
      await tester.pump();
      expect(find.text('REST · ROUND 1/8'), findsOneWidget);
      expect(find.text('00:05'), findsOneWidget);
    });

    testWidgets('paused and complete states', (tester) async {
      final controller = session(
        WorkoutTimerConfiguration.amrap(totalSeconds: 600),
      )..start();
      await pumpDisplay(tester, controller);

      controller.pause();
      await tester.pump();
      expect(find.text('PAUSED'), findsOneWidget);

      controller
        ..resume()
        ..finish();
      await tester.pump();
      expect(find.text('COMPLETE'), findsOneWidget);
      final progress = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(progress.value, 1);
    });

    testWidgets('a recording without a timer shows elapsed time', (
      tester,
    ) async {
      final controller = session(null)..start();
      await pumpDisplay(tester, controller);
      advance(controller, 42);
      await tester.pump();

      expect(find.text('ELAPSED'), findsOneWidget);
      expect(find.text('00:42'), findsOneWidget);
    });
  });

  group('ScoreControls', () {
    testWidgets('AMRAP round counter', (tester) async {
      final controller = session(
        WorkoutTimerConfiguration.amrap(totalSeconds: 600),
      )..start();
      await pumpDisplay(tester, controller);

      final remove = find.byTooltip('Remove a round');
      expect(
        tester
            .widget<IconButton>(
              find.ancestor(of: remove, matching: find.byType(IconButton)),
            )
            .onPressed,
        isNull,
      );

      await tester.tap(find.text('+ ROUND'));
      await tester.tap(find.text('+ ROUND'));
      await tester.pump();
      expect(controller.roundsCompleted, 2);
      expect(find.text('2'), findsOneWidget);

      await tester.tap(remove);
      await tester.pump();
      expect(controller.roundsCompleted, 1);
    });

    testWidgets('rounds cannot be added before the start', (tester) async {
      final controller = session(
        WorkoutTimerConfiguration.amrap(totalSeconds: 600),
        countdown: 10,
      )..start();
      await pumpDisplay(tester, controller);

      await tester.tap(find.text('+ ROUND'));
      await tester.pump();
      expect(controller.roundsCompleted, 0);
    });

    testWidgets('For Time finish button ends the workout', (tester) async {
      final controller = session(
        WorkoutTimerConfiguration.forTime(totalSeconds: 600),
      )..start();
      await pumpDisplay(tester, controller);
      advance(controller, 200);
      await tester.pump();

      await tester.tap(find.text('FINISH'));
      await tester.pump();
      expect(controller.status, SessionStatus.finished);
      expect(controller.elapsedSeconds, 200);
      expect(find.text('FINISH'), findsNothing);
    });

    testWidgets('EMOM and Tabata have no score controls', (tester) async {
      final controller = session(
        WorkoutTimerConfiguration.emom(rounds: 5, intervalSeconds: 60),
      )..start();
      await pumpDisplay(tester, controller);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('compact AMRAP counter for the camera view', (tester) async {
      final controller = session(
        WorkoutTimerConfiguration.amrap(totalSeconds: 600),
      )..start();
      await pumpDisplay(tester, controller, compact: true);

      expect(find.text('0 rounds'), findsOneWidget);
      await tester.tap(find.text('0 rounds'));
      await tester.pump();
      expect(find.text('1 round'), findsOneWidget);

      await tester.tap(find.byTooltip('Remove a round'));
      await tester.pump();
      expect(find.text('0 rounds'), findsOneWidget);
    });

    testWidgets('compact For Time finish', (tester) async {
      final controller = session(
        WorkoutTimerConfiguration.forTime(totalSeconds: 600),
      )..start();
      await pumpDisplay(tester, controller, compact: true);

      await tester.tap(find.text('Finish'));
      await tester.pump();
      expect(controller.status, SessionStatus.finished);
    });
  });
}
