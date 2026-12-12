import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wodreplog/domain/workout_models.dart';
import 'package:wodreplog/domain/workout_timer.dart';
import 'package:wodreplog/ui/workout/workout_setup_screen.dart';
import 'package:wodreplog/ui/workout/workout_tab.dart';

import '../support/test_app.dart';

void main() {
  final fran = benchmarkWorkouts.firstWhere((preset) => preset.name == 'Fran');

  WorkoutResult franResult(String id, int? finish) => WorkoutResult(
    id: id,
    name: 'fran',
    configuration: fran.configuration,
    performedAt: DateTime(2026, 3, 1),
    elapsedSeconds: finish ?? fran.configuration.totalWorkoutSeconds,
    finishSeconds: finish,
  );

  group('bestResultFor', () {
    test('picks the best matching result, ignoring name case', () {
      final best = bestResultFor(fran, [
        franResult('a', 300),
        franResult('b', 250),
        franResult('c', null),
      ]);
      expect(best?.id, 'b');
    });

    test('a single scored result counts, a capped one does not', () {
      expect(bestResultFor(fran, [franResult('a', 300)])?.id, 'a');
      expect(bestResultFor(fran, [franResult('a', null)]), isNull);
    });

    test('results with another timer setup do not count', () {
      final other = WorkoutResult(
        id: 'x',
        name: 'Fran',
        configuration: WorkoutTimerConfiguration.forTime(totalSeconds: 60),
        performedAt: DateTime(2026),
        elapsedSeconds: 40,
        finishSeconds: 40,
      );
      expect(bestResultFor(fran, [other]), isNull);
      expect(bestResultFor(fran, const []), isNull);
    });
  });

  final preset = WorkoutPreset(
    id: 'p1',
    name: 'Garage AMRAP',
    description: '',
    configuration: WorkoutTimerConfiguration.amrap(totalSeconds: 900),
  );

  Future<TestApp> open(
    WidgetTester tester, {
    List<WorkoutPreset> presets = const [],
    List<WorkoutResult> results = const [],
  }) async {
    final app = await createTestApp(
      tester,
      seed: (app) async {
        for (final preset in presets) {
          await app.workouts.savePreset(preset);
        }
        await app.workouts.saveResults(results);
      },
    );
    await pumpScreen(tester, app, const Scaffold(body: WorkoutTab()));
    return app;
  }

  testWidgets('lists the formats with their default setup', (tester) async {
    await open(tester);

    for (final title in ['AMRAP', 'EMOM', 'FOR TIME', 'TABATA']) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('10:00'), findsOneWidget);
    expect(find.text('10 × 01:00'), findsOneWidget);
    expect(find.text('15:00 cap'), findsOneWidget);
    expect(find.text('8 × 00:20 / 00:10'), findsOneWidget);
    expect(find.text('MY WORKOUTS'), findsNothing);
  });

  testWidgets('a format opens the setup screen', (tester) async {
    await open(tester);
    await tapAndSettle(tester, find.text('EMOM'));

    final setup = tester.widget<WorkoutSetupScreen>(
      find.byType(WorkoutSetupScreen),
    );
    expect(setup.initialConfiguration.type, WorkoutTimerType.emom);
    expect(setup.initialConfiguration.rounds, 10);
    expect(setup.preset, isNull);
  });

  testWidgets('saved workouts open for editing', (tester) async {
    await open(tester, presets: [preset]);

    expect(find.text('MY WORKOUTS'), findsOneWidget);
    expect(find.text('AMRAP · 15:00'), findsOneWidget);
    await tapAndSettle(tester, find.text('Garage AMRAP'));

    final setup = tester.widget<WorkoutSetupScreen>(
      find.byType(WorkoutSetupScreen),
    );
    expect(setup.preset?.id, 'p1');
    expect(setup.initialName, 'Garage AMRAP');
    expect(find.text('GARAGE AMRAP'), findsOneWidget);
  });

  testWidgets('a saved workout can be deleted', (tester) async {
    final app = await open(tester, presets: [preset]);

    await tapAndSettle(tester, find.byTooltip('Delete'));
    expect(
      find.text('Delete the saved workout "Garage AMRAP"?'),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Delete').last);

    expect(find.text('Garage AMRAP'), findsNothing);
    expect(await tester.runAsync(app.workouts.presets), isEmpty);
  });

  testWidgets('benchmarks show the best logged score', (tester) async {
    await open(tester, results: [franResult('a', 300), franResult('b', 250)]);

    expect(find.text('FRAN'), findsOneWidget);
    expect(find.text('Best 04:10'), findsOneWidget);
    expect(find.text('Not done yet'), findsWidgets);
  });

  testWidgets('a benchmark opens with its name', (tester) async {
    await open(tester);
    await tapAndSettle(tester, find.text('FRAN'));

    final setup = tester.widget<WorkoutSetupScreen>(
      find.byType(WorkoutSetupScreen),
    );
    expect(setup.initialName, 'Fran');
    expect(setup.initialConfiguration, fran.configuration);
  });
}
