import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wodreplog/domain/qualifiers.dart';
import 'package:wodreplog/domain/workout_models.dart';
import 'package:wodreplog/domain/workout_timer.dart';
import 'package:wodreplog/ui/workout/recorder_screen.dart';
import 'package:wodreplog/ui/workout/workout_run_screen.dart';
import 'package:wodreplog/ui/workout/workout_setup_screen.dart';

import '../support/fake_camera.dart';
import '../support/test_app.dart';

void main() {
  Future<TestApp> open(
    WidgetTester tester,
    WorkoutTimerConfiguration config, {
    String name = '',
    WorkoutPreset? preset,
    QualifierEntry? qualifier,
    List<CameraDescription> cameras = const [],
    Map<String, Object> prefs = const {},
  }) async {
    final app = await createTestApp(tester, cameras: cameras, prefs: prefs);
    await pumpScreen(
      tester,
      app,
      WorkoutSetupScreen(
        initialConfiguration: config,
        initialName: name,
        preset: preset,
        qualifier: qualifier,
      ),
    );
    return app;
  }

  Future<void> tapStep(WidgetTester tester, String tooltip, {int index = 0}) =>
      tapAndSettle(tester, find.byTooltip(tooltip).at(index));

  /// Starts the session and returns the run screen's setup.
  Future<WorkoutRunScreen> start(WidgetTester tester) async {
    await tester.tap(find.text('START TIMER'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return tester.widget<WorkoutRunScreen>(find.byType(WorkoutRunScreen));
  }

  testWidgets('AMRAP: steppers change the duration', (tester) async {
    await open(tester, WorkoutTimerConfiguration.amrap(totalSeconds: 600));

    expect(find.text('AMRAP'), findsWidgets);
    expect(find.text('10:00'), findsOneWidget);
    expect(find.text('Total 10:00'), findsOneWidget);

    await tapStep(tester, '+ MIN');
    await tapStep(tester, '+ SEC');
    await tapStep(tester, '+ SEC');
    expect(find.text('11:10'), findsOneWidget);
    expect(find.text('Total 11:10'), findsOneWidget);

    await tapStep(tester, '− MIN');
    await tapStep(tester, '− SEC');
    expect(find.text('10:05'), findsOneWidget);

    final run = await start(tester);
    expect(run.setup.configuration!.workSeconds, 605);
    expect(run.setup.name, 'AMRAP');
  });

  testWidgets('steppers stop at their limits', (tester) async {
    await open(tester, WorkoutTimerConfiguration.amrap(totalSeconds: 55));

    IconButton button(String tooltip) => tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip(tooltip).first,
        matching: find.byType(IconButton),
      ),
    );
    expect(button('− MIN').onPressed, isNull);
    expect(button('+ SEC').onPressed, isNull, reason: '55 s is the max');
  });

  testWidgets('a zero duration is rejected', (tester) async {
    await open(tester, WorkoutTimerConfiguration.amrap(totalSeconds: 5));
    await tapStep(tester, '− SEC');
    expect(find.text('00:00'), findsOneWidget);

    await tester.tap(find.text('START TIMER'));
    await tester.pumpAndSettle();
    expect(find.text('Set a duration and at least one round.'), findsOneWidget);
    expect(find.byType(WorkoutRunScreen), findsNothing);
  });

  testWidgets('EMOM: rounds and interval', (tester) async {
    await open(
      tester,
      WorkoutTimerConfiguration.emom(rounds: 10, intervalSeconds: 60),
    );
    expect(find.text('Total 10:00'), findsOneWidget);

    await tapStep(tester, '+');
    await tapStep(tester, '+');
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Total 12:00'), findsOneWidget);
  });

  testWidgets('Tabata: work and rest intervals', (tester) async {
    await open(
      tester,
      WorkoutTimerConfiguration.tabata(
        rounds: 8,
        workSeconds: 20,
        restSeconds: 10,
      ),
    );
    expect(find.text('WORK INTERVAL'), findsOneWidget);
    expect(find.text('REST INTERVAL'), findsOneWidget);
    expect(find.text('Total 03:50'), findsOneWidget);

    // Second "+ SEC" belongs to the rest interval.
    await tapStep(tester, '+ SEC', index: 1);
    expect(find.text('00:15'), findsOneWidget);

    final run = await start(tester);
    expect(run.setup.configuration!.restSeconds, 15);
    expect(run.setup.configuration!.rounds, 8);
  });

  testWidgets('the countdown is remembered for next time', (tester) async {
    final app = await open(
      tester,
      WorkoutTimerConfiguration.forTime(totalSeconds: 600),
      name: 'Fran',
    );
    expect(find.text('FRAN'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    // The countdown stepper is the only plain "+" on a For Time setup.
    await tapStep(tester, '+');
    await tapStep(tester, '+');
    final run = await start(tester);

    expect(run.setup.countdownSeconds, 5);
    expect(run.setup.name, 'Fran');
    expect(app.settings.timerCountdownSeconds, 5);
  });

  testWidgets('the workout name is used as the title', (tester) async {
    await open(tester, WorkoutTimerConfiguration.amrap(totalSeconds: 600));
    await tester.enterText(find.byType(TextField).first, 'Cindy');
    await tester.pump();
    expect(find.text('CINDY'), findsOneWidget);
  });

  testWidgets('saves the setup as a workout', (tester) async {
    final app = await open(
      tester,
      WorkoutTimerConfiguration.amrap(totalSeconds: 600),
    );

    await tapAndSettle(tester, find.byTooltip('Save workout'));
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '  Garage AMRAP ',
    );
    await tapAndSettle(tester, find.text('Save'));

    expect(find.text('Workout saved'), findsOneWidget);
    expect(find.text('GARAGE AMRAP'), findsOneWidget);
    final presets = await tester.runAsync(app.workouts.presets);
    expect(presets!.single.name, 'Garage AMRAP');
    expect(presets.single.configuration.workSeconds, 600);
  });

  testWidgets('cancelling the name dialog saves nothing', (tester) async {
    final app = await open(
      tester,
      WorkoutTimerConfiguration.amrap(totalSeconds: 600),
    );
    await tapAndSettle(tester, find.byTooltip('Save workout'));
    await tapAndSettle(tester, find.text('Cancel'));
    expect(await tester.runAsync(app.workouts.presets), isEmpty);
  });

  testWidgets('editing a saved workout updates it', (tester) async {
    final preset = WorkoutPreset(
      id: 'p1',
      name: 'Garage AMRAP',
      description: 'Bring chalk',
      configuration: WorkoutTimerConfiguration.amrap(totalSeconds: 600),
    );
    final app = await open(
      tester,
      preset.configuration,
      name: preset.name,
      preset: preset,
    );
    await tapStep(tester, '+ MIN');
    await tapAndSettle(tester, find.byTooltip('Save workout'));
    await tapAndSettle(tester, find.text('Save'));

    final saved = (await tester.runAsync(app.workouts.presets))!.single;
    expect(saved.id, 'p1');
    expect(saved.description, 'Bring chalk');
    expect(saved.configuration.workSeconds, 660);
  });

  group('proof video', () {
    testWidgets('cannot be turned on without a camera', (tester) async {
      await open(tester, WorkoutTimerConfiguration.amrap(totalSeconds: 600));
      expect(find.text('No camera available on this device.'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
    });

    testWidgets('asks for athlete and event and opens the camera', (
      tester,
    ) async {
      final app = await open(
        tester,
        WorkoutTimerConfiguration.amrap(totalSeconds: 600),
        cameras: const [backCamera],
        prefs: {'athleteName': 'Sam'},
      );

      await tapAndSettle(tester, find.byType(Switch));
      expect(find.text('OPEN CAMERA'), findsOneWidget);
      // Recording has its own, longer countdown.
      expect(find.text('10'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Sam'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Event name'),
        'Garage Games',
      );

      await tester.tap(find.text('OPEN CAMERA'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final recorder = tester.widget<RecorderScreen>(
        find.byType(RecorderScreen),
      );
      expect(recorder.setup.athleteName, 'Sam');
      expect(recorder.setup.eventName, 'Garage Games');
      expect(recorder.setup.countdownSeconds, 10);
      expect(app.settings.recordProof, isTrue);
      expect(app.settings.eventName, 'Garage Games');
    });
  });

  group('qualifier mode', () {
    QualifierEntry template({String event = '', String workout = ''}) =>
        QualifierEntry(
          id: '',
          event: event,
          workout: workout,
          division: QualifierDivision.rx,
          scoreType: QualifierScoreType.time,
          performedAt: DateTime(2026, 2, 27),
        );

    testWidgets('asks for event and workout before starting', (tester) async {
      await open(
        tester,
        WorkoutTimerConfiguration.forTime(totalSeconds: 900),
        qualifier: template(),
      );
      expect(find.text('RECORD ATTEMPT'), findsOneWidget);
      expect(find.byTooltip('Save workout'), findsNothing);

      await tester.tap(find.text('START TIMER'));
      await tester.pumpAndSettle();
      expect(find.text('Enter the event'), findsOneWidget);
      // Let the snackbar clear the start button.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('setup-qualifier-event')),
        'Open 2026',
      );
      await tester.tap(find.text('START TIMER'));
      await tester.pumpAndSettle();
      expect(find.text('Enter the workout'), findsOneWidget);
      expect(find.byType(WorkoutRunScreen), findsNothing);
    });

    testWidgets('prefills from the template and builds the overlay title', (
      tester,
    ) async {
      final app = await open(
        tester,
        WorkoutTimerConfiguration.forTime(totalSeconds: 900),
        qualifier: template(event: 'Open 2026', workout: '26.1'),
        prefs: {'recorderEventName': 'Garage Games'},
      );
      expect(find.text('26.1'), findsWidgets);
      await tapAndSettle(tester, find.text('Foundations'));

      final run = await start(tester);
      expect(run.setup.name, '26.1 · Foundations');
      expect(run.setup.eventName, 'Open 2026');
      final attempt = run.setup.qualifier!;
      expect(attempt.event, 'Open 2026');
      expect(attempt.workout, '26.1');
      expect(attempt.division, QualifierDivision.foundations);
      expect(attempt.scoreType, QualifierScoreType.time);
      // The attempt's event does not replace the default event name.
      expect(app.settings.eventName, 'Garage Games');
    });

    testWidgets('switching the timer picks matching defaults', (tester) async {
      await open(
        tester,
        WorkoutTimerConfiguration.forTime(totalSeconds: 900),
        qualifier: template(event: 'Open 2026', workout: '26.2'),
      );
      expect(find.text('Total 15:00'), findsOneWidget);

      await tapAndSettle(tester, find.widgetWithText(ChoiceChip, 'AMRAP'));
      expect(find.text('Total 12:00'), findsOneWidget);
      var run = await start(tester);
      expect(run.setup.qualifier!.scoreType, QualifierScoreType.roundsReps);
      expect(run.setup.configuration!.type, WorkoutTimerType.amrap);

      await tester.tap(find.byTooltip('Leave'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Leave').last);
      await tester.pumpAndSettle();

      await tapAndSettle(tester, find.widgetWithText(ChoiceChip, 'Tabata'));
      expect(find.text('Total 03:50'), findsOneWidget);
      run = await start(tester);
      expect(run.setup.qualifier!.scoreType, QualifierScoreType.reps);
    });

    testWidgets('recording is on by default when there is a camera', (
      tester,
    ) async {
      await open(
        tester,
        WorkoutTimerConfiguration.forTime(totalSeconds: 900),
        qualifier: template(event: 'Open 2026', workout: '26.1'),
        cameras: const [backCamera],
      );
      expect(find.text('OPEN CAMERA'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      // The event is asked for above, not again under the switch.
      expect(find.widgetWithText(TextField, 'Event name'), findsNothing);
    });
  });
}
