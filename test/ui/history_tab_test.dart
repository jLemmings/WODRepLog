import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wodreplog/domain/workout_models.dart';
import 'package:wodreplog/domain/workout_timer.dart';
import 'package:wodreplog/ui/history/history_tab.dart';

import '../support/test_app.dart';

void main() {
  final fran = WorkoutTimerConfiguration.forTime(totalSeconds: 600);
  final cindy = WorkoutTimerConfiguration.amrap(totalSeconds: 1200);

  WorkoutResult result(
    String id,
    String name,
    WorkoutTimerConfiguration config,
    DateTime date, {
    int? finish,
    int? rounds,
    int? reps,
    String notes = '',
    bool video = false,
  }) => WorkoutResult(
    id: id,
    name: name,
    configuration: config,
    performedAt: date,
    elapsedSeconds: finish ?? config.totalWorkoutSeconds,
    finishSeconds: finish,
    rounds: rounds,
    reps: reps,
    notes: notes,
    videoSaved: video,
  );

  final seedResults = [
    result('f1', 'Fran', fran, DateTime(2026, 3, 10), finish: 300),
    result(
      'f2',
      'Fran',
      fran,
      DateTime(2026, 3, 2),
      finish: 272,
      notes: 'PR!',
      video: true,
    ),
    result('c1', 'Cindy', cindy, DateTime(2026, 2, 14), rounds: 18, reps: 10),
  ];

  Future<TestApp> open(
    WidgetTester tester, {
    List<WorkoutResult> results = const [],
  }) async {
    final app = await createTestApp(
      tester,
      seed: (app) => app.workouts.saveResults(results),
    );
    await pumpScreen(tester, app, const Scaffold(body: HistoryTab()));
    return app;
  }

  testWidgets('empty history', (tester) async {
    await open(tester);
    expect(find.textContaining('No workouts logged yet'), findsOneWidget);
  });

  testWidgets('groups results by month with scores', (tester) async {
    await open(tester, results: seedResults);

    expect(find.text('MARCH 2026'), findsOneWidget);
    expect(find.text('FEBRUARY 2026'), findsOneWidget);
    expect(find.text('05:00'), findsOneWidget);
    expect(find.text('04:32'), findsOneWidget);
    expect(find.text('18 + 10'), findsOneWidget);
    expect(find.text('PR!'), findsOneWidget);
    expect(find.text('For Time 10:00 cap · Video recorded'), findsOneWidget);
    expect(
      find.text('Tap a workout to edit it. Swipe left to delete.'),
      findsOneWidget,
    );

    // Newest first.
    final march = tester.getTopLeft(find.text('MARCH 2026')).dy;
    final february = tester.getTopLeft(find.text('FEBRUARY 2026')).dy;
    expect(march, lessThan(february));
  });

  testWidgets('marks the best of repeated workouts', (tester) async {
    await open(tester, results: seedResults);
    // Only the faster Fran; a single Cindy is never "best".
    expect(find.text('BEST'), findsOneWidget);
    final best = tester.getCenter(find.text('BEST')).dy;
    final faster = tester.getCenter(find.text('04:32')).dy;
    expect((best - faster).abs(), lessThan(40));
  });

  testWidgets('filters by format', (tester) async {
    await open(tester, results: seedResults);

    await tapAndSettle(tester, find.widgetWithText(ChoiceChip, 'AMRAP'));
    expect(find.text('18 + 10'), findsOneWidget);
    expect(find.text('04:32'), findsNothing);

    await tapAndSettle(tester, find.widgetWithText(ChoiceChip, 'EMOM'));
    expect(find.textContaining('No workouts logged yet'), findsOneWidget);

    await tapAndSettle(tester, find.widgetWithText(ChoiceChip, 'All'));
    expect(find.text('04:32'), findsOneWidget);
    expect(find.text('18 + 10'), findsOneWidget);
  });

  testWidgets('tapping a result edits it', (tester) async {
    final app = await open(tester, results: seedResults);

    await tapAndSettle(tester, find.text('18 + 10'));
    expect(find.text('Edit result'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Rounds'), '19');
    await tapAndSettle(tester, find.text('Save'));

    expect(find.text('19 + 10'), findsOneWidget);
    final results = await tester.runAsync(app.workouts.results);
    expect(results!.firstWhere((r) => r.id == 'c1').rounds, 19);
  });

  testWidgets('long press deletes after confirming', (tester) async {
    final app = await open(tester, results: seedResults);

    await tester.longPress(find.text('18 + 10'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this result for "Cindy"?'), findsOneWidget);
    await tapAndSettle(tester, find.text('Cancel'));
    expect(find.text('18 + 10'), findsOneWidget);

    await tester.longPress(find.text('18 + 10'));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Delete'));
    expect(find.text('18 + 10'), findsNothing);
    expect(await tester.runAsync(app.workouts.results), hasLength(2));
  });

  testWidgets('swiping left deletes after confirming', (tester) async {
    final app = await open(tester, results: seedResults);

    await tester.drag(find.text('18 + 10'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Delete'));

    expect(find.text('18 + 10'), findsNothing);
    final remaining = await tester.runAsync(app.workouts.results);
    expect(remaining!.map((r) => r.id), isNot(contains('c1')));
  });

  testWidgets('dates follow the app language', (tester) async {
    final app = await createTestApp(
      tester,
      seed: (app) => app.workouts.saveResults(seedResults),
    );
    await pumpScreen(
      tester,
      app,
      const Scaffold(body: HistoryTab()),
      locale: const Locale('de'),
    );
    expect(find.text('MÄRZ 2026'), findsOneWidget);
    expect(find.text('Gekappt'), findsNothing);
  });
}
