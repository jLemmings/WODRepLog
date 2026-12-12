import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wodreplog/domain/qualifiers.dart';
import 'package:wodreplog/domain/strength_tools.dart';
import 'package:wodreplog/ui/qualifiers/qualifier_entry_sheet.dart';
import 'package:wodreplog/ui/qualifiers/qualifiers_tab.dart';
import 'package:wodreplog/ui/workout/workout_setup_screen.dart';

import '../support/test_app.dart';

void main() {
  QualifierEntry attempt(
    String id,
    String workout,
    DateTime date, {
    String event = 'Open 2026',
    QualifierScoreType type = QualifierScoreType.time,
    QualifierDivision division = QualifierDivision.rx,
    int? time,
    int? rounds,
    int? reps,
    double? load,
    int? tiebreak,
    bool submitted = false,
    bool video = false,
    String notes = '',
  }) => QualifierEntry(
    id: id,
    event: event,
    workout: workout,
    division: division,
    scoreType: type,
    performedAt: date,
    timeSeconds: time,
    rounds: rounds,
    reps: reps,
    loadKg: load,
    tiebreakSeconds: tiebreak,
    submitted: submitted,
    videoSaved: video,
    notes: notes,
  );

  final seed = [
    attempt('a1', '26.1', DateTime(2026, 2, 27), time: 560),
    attempt(
      'a2',
      '26.1',
      DateTime(2026, 3, 1),
      time: 522,
      tiebreak: 301,
      submitted: true,
      video: true,
      notes: 'Redo',
    ),
    attempt(
      'b1',
      '26.10',
      DateTime(2026, 3, 20),
      type: QualifierScoreType.load,
      load: 100,
    ),
    attempt(
      'c1',
      '26.2',
      DateTime(2026, 3, 6),
      type: QualifierScoreType.roundsReps,
      rounds: 7,
      reps: 14,
    ),
    attempt(
      'q1',
      'Event 1',
      DateTime(2025, 6, 1),
      event: 'Quarterfinal 2025',
      type: QualifierScoreType.reps,
      reps: 214,
      division: QualifierDivision.scaled,
    ),
  ];

  group('qualifiers tab', () {
    Future<TestApp> open(
      WidgetTester tester, {
      List<QualifierEntry> entries = const [],
      Map<String, Object> prefs = const {},
    }) async {
      final app = await createTestApp(
        tester,
        prefs: prefs,
        seed: (app) => app.qualifiers.saveAll(entries),
      );
      await pumpScreen(tester, app, const Scaffold(body: QualifiersTab()));
      return app;
    }

    testWidgets('empty state offers logging and recording', (tester) async {
      await open(tester);
      expect(find.textContaining('No qualifier workouts yet'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Log attempt'), findsOneWidget);
      expect(
        find.widgetWithText(OutlinedButton, 'Record attempt'),
        findsOneWidget,
      );
    });

    testWidgets('groups by event and sorts workouts naturally', (tester) async {
      await open(tester, entries: seed);

      double y(String text) => tester.getTopLeft(find.text(text)).dy;
      // Newest event first.
      expect(y('OPEN 2026'), lessThan(y('QUARTERFINAL 2025')));
      // 26.2 before 26.10.
      expect(y('26.1'), lessThan(y('26.2')));
      expect(y('26.2'), lessThan(y('26.10')));
      expect(y('26.10'), lessThan(y('EVENT 1')));
    });

    testWidgets('shows scores, tags and details', (tester) async {
      await open(tester, entries: seed);

      expect(find.text('08:42'), findsOneWidget);
      expect(find.text('09:20'), findsOneWidget);
      expect(find.text('7 + 14'), findsOneWidget);
      expect(find.text('100 kg'), findsOneWidget);
      expect(find.text('214 reps'), findsOneWidget);
      expect(find.text('Rx · TB 05:01'), findsOneWidget);
      expect(find.text('Video recorded · Redo'), findsOneWidget);
      expect(find.text('SUBMITTED'), findsOneWidget);
      // Only 26.1 has two attempts to compare.
      expect(find.text('BEST'), findsOneWidget);
    });

    testWidgets('loads follow the unit setting', (tester) async {
      await open(tester, entries: seed, prefs: {'weightUnit': 'lb'});
      expect(find.text('220.46 lb'), findsOneWidget);
    });

    testWidgets('tapping an attempt edits it', (tester) async {
      final app = await open(tester, entries: seed);

      await tapAndSettle(tester, find.text('7 + 14'));
      expect(find.text('EDIT ATTEMPT'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextFormField, 'Rounds'), '8');
      await tapAndSettle(tester, find.text('Save attempt'));

      expect(find.text('8 + 14'), findsOneWidget);
      final all = await tester.runAsync(app.qualifiers.all);
      expect(all!.firstWhere((e) => e.id == 'c1').rounds, 8);
      expect(all, hasLength(seed.length));
    });

    testWidgets('deleting from the sheet asks first', (tester) async {
      final app = await open(tester, entries: seed);

      await tapAndSettle(tester, find.text('7 + 14'));
      await tapAndSettle(tester, find.byTooltip('Delete'));
      expect(find.text('Delete this attempt at 26.2?'), findsOneWidget);
      await tapAndSettle(tester, find.text('Delete').last);

      expect(find.text('7 + 14'), findsNothing);
      expect(await tester.runAsync(app.qualifiers.all), hasLength(4));
    });

    testWidgets('swiping left deletes after confirming', (tester) async {
      final app = await open(tester, entries: seed);

      await tester.drag(find.text('214 reps'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      await tapAndSettle(tester, find.text('Delete'));

      expect(find.text('214 reps'), findsNothing);
      expect(find.text('QUARTERFINAL 2025'), findsNothing);
      expect(await tester.runAsync(app.qualifiers.all), hasLength(4));
    });

    testWidgets('long press deletes after confirming', (tester) async {
      final app = await open(tester, entries: seed);

      await tester.longPress(find.text('100 kg'));
      await tester.pumpAndSettle();
      await tapAndSettle(tester, find.text('Cancel'));
      expect(find.text('100 kg'), findsOneWidget);

      await tester.longPress(find.text('100 kg'));
      await tester.pumpAndSettle();
      await tapAndSettle(tester, find.text('Delete'));
      expect(find.text('100 kg'), findsNothing);
      expect(await tester.runAsync(app.qualifiers.all), hasLength(4));
    });

    testWidgets('logging another attempt starts from the workout', (
      tester,
    ) async {
      final app = await open(tester, entries: seed);

      // The "+" next to the 26.2 heading.
      final group = find.ancestor(
        of: find.text('26.2'),
        matching: find.byType(Row),
      );
      await tapAndSettle(
        tester,
        find.descendant(of: group, matching: find.byTooltip('Log attempt')),
      );
      expect(find.text('LOG ATTEMPT'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Open 2026'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '26.2'), findsOneWidget);
      // The previous score is not copied.
      expect(find.widgetWithText(TextFormField, '7'), findsNothing);

      await tester.enterText(find.widgetWithText(TextFormField, 'Rounds'), '9');
      await tapAndSettle(tester, find.text('Save attempt'));
      final all = await tester.runAsync(app.qualifiers.all);
      final added = all!.where((e) => e.workout == '26.2' && e.rounds == 9);
      expect(added, hasLength(1));
      expect(added.single.scoreType, QualifierScoreType.roundsReps);
    });

    testWidgets('recording opens the setup in qualifier mode', (tester) async {
      await open(tester, entries: seed);

      await tapAndSettle(tester, find.byTooltip('Record attempt').first);
      final setup = tester.widget<WorkoutSetupScreen>(
        find.byType(WorkoutSetupScreen),
      );
      // A new workout starts in the most recent event.
      expect(setup.qualifier!.event, 'Open 2026');
      expect(setup.qualifier!.workout, isEmpty);
      expect(find.text('RECORD ATTEMPT'), findsOneWidget);
    });

    testWidgets('recording a known workout keeps its scoring', (tester) async {
      await open(tester, entries: seed);

      final group = find.ancestor(
        of: find.text('26.2'),
        matching: find.byType(Row),
      );
      await tapAndSettle(
        tester,
        find.descendant(of: group, matching: find.byTooltip('Record attempt')),
      );
      final setup = tester.widget<WorkoutSetupScreen>(
        find.byType(WorkoutSetupScreen),
      );
      expect(setup.qualifier!.workout, '26.2');
      expect(setup.qualifier!.scoreType, QualifierScoreType.roundsReps);
      // Rounds + reps scoring starts with an AMRAP.
      expect(setup.initialConfiguration.workSeconds, 12 * 60);
    });
  });

  group('qualifier entry sheet', () {
    Future<QualifierSheetResult? Function()> open(
      WidgetTester tester, {
      WeightUnit unit = WeightUnit.kg,
      List<String> knownEvents = const [],
      QualifierEntry? existing,
      QualifierEntry? initial,
    }) async {
      final app = await createTestApp(tester);
      QualifierSheetResult? result;
      await pumpScreen(
        tester,
        app,
        Launcher((context) async {
          result = await showQualifierEntrySheet(
            context,
            unit: unit,
            knownEvents: knownEvents,
            existing: existing,
            initial: initial,
          );
        }),
      );
      await tester.tap(find.text('launch'));
      await tester.pumpAndSettle();
      return () => result;
    }

    Finder field(String label) => find.widgetWithText(TextFormField, label);

    Future<void> save(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Save attempt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save attempt'));
      await tester.pumpAndSettle();
    }

    Future<void> scoreBy(WidgetTester tester, String label) async {
      await tester.tap(find.widgetWithText(ChoiceChip, label));
      await tester.pumpAndSettle();
    }

    Future<void> fillNames(WidgetTester tester) async {
      await tester.enterText(
        find.byKey(const ValueKey('qualifier-event')),
        'Open 2026',
      );
      await tester.enterText(
        find.byKey(const ValueKey('qualifier-workout')),
        '26.1',
      );
    }

    QualifierEntry saved(QualifierSheetResult? Function() result) =>
        (result()! as QualifierSaved).entry;

    testWidgets('requires event, workout and a time', (tester) async {
      final result = await open(tester);
      await save(tester);

      expect(find.text('Enter the event'), findsOneWidget);
      expect(find.text('Enter the workout'), findsOneWidget);
      expect(find.text('Enter a time like 12:34'), findsOneWidget);
      expect(result(), isNull);

      await fillNames(tester);
      await tester.enterText(
        find.byKey(const ValueKey('qualifier-time')),
        '0:00',
      );
      await save(tester);
      expect(find.text('Enter a time like 12:34'), findsOneWidget);
    });

    testWidgets('a capped time asks for reps', (tester) async {
      final result = await open(tester);
      await fillNames(tester);
      await tester.tap(find.text('Hit the time cap'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('qualifier-time')), findsNothing);

      await tester.enterText(field('Reps at the cap'), '180');
      await tester.ensureVisible(find.text('Submitted'));
      await tester.tap(find.text('Submitted'));
      await tester.enterText(field('Tiebreak (optional, mm:ss)'), '6:30');
      await save(tester);

      final entry = saved(result);
      expect(entry.timeSeconds, isNull);
      expect(entry.reps, 180);
      expect(entry.isCapped, isTrue);
      expect(entry.tiebreakSeconds, 390);
      expect(entry.submitted, isTrue);
      expect(entry.division, QualifierDivision.rx);
    });

    testWidgets('an invalid tiebreak is rejected', (tester) async {
      final result = await open(tester);
      await fillNames(tester);
      await tester.enterText(
        find.byKey(const ValueKey('qualifier-time')),
        '8:42',
      );
      await tester.enterText(field('Tiebreak (optional, mm:ss)'), 'later');
      await save(tester);
      expect(find.text('Enter a time like 12:34'), findsOneWidget);
      expect(result(), isNull);
    });

    testWidgets('reps scoring', (tester) async {
      final result = await open(tester);
      await fillNames(tester);
      await scoreBy(tester, 'Reps');
      await tester.enterText(field('Reps'), '-3');
      await save(tester);
      expect(find.text('Enter reps'), findsOneWidget);

      await tester.enterText(field('Reps'), '214');
      await tester.tap(find.text('Scaled'));
      await save(tester);
      final entry = saved(result);
      expect(entry.scoreType, QualifierScoreType.reps);
      expect(entry.reps, 214);
      expect(entry.timeSeconds, isNull);
      expect(entry.division, QualifierDivision.scaled);
    });

    testWidgets('rounds + reps: reps may be left empty', (tester) async {
      final result = await open(tester);
      await fillNames(tester);
      await scoreBy(tester, 'Rounds + reps');
      await save(tester);
      expect(find.text('Enter rounds'), findsOneWidget);

      await tester.enterText(field('Rounds'), '7');
      await save(tester);
      final entry = saved(result);
      expect(entry.rounds, 7);
      expect(entry.reps, 0);
    });

    testWidgets('loads are entered in the display unit', (tester) async {
      final result = await open(tester, unit: WeightUnit.lb);
      await fillNames(tester);
      await scoreBy(tester, 'Load');
      await tester.enterText(field('Weight (lb)'), '0');
      await save(tester);
      expect(find.text('Enter a weight'), findsOneWidget);

      await tester.enterText(field('Weight (lb)'), '225,5');
      await save(tester);
      expect(saved(result).loadKg, closeTo(102.28, 0.01));
    });

    testWidgets('editing keeps an unchanged load exactly', (tester) async {
      final existing = attempt(
        'b1',
        '26.10',
        DateTime(2026, 3, 20),
        type: QualifierScoreType.load,
        load: 100,
      );
      final result = await open(
        tester,
        unit: WeightUnit.lb,
        existing: existing,
      );
      expect(find.widgetWithText(TextFormField, '220.46'), findsOneWidget);
      await tester.enterText(field('Notes'), 'Belt');
      await save(tester);

      final entry = saved(result);
      expect(entry.id, 'b1');
      expect(entry.loadKg, 100);
      expect(entry.notes, 'Belt');
    });

    testWidgets('event suggestions fill the event', (tester) async {
      await open(tester, knownEvents: ['Open 2026', 'Quarterfinal 2025']);
      // The newest event is prefilled; both are offered.
      expect(find.widgetWithText(TextFormField, 'Open 2026'), findsOneWidget);
      await tester.tap(find.widgetWithText(ActionChip, 'Quarterfinal 2025'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(TextFormField, 'Quarterfinal 2025'),
        findsOneWidget,
      );
    });

    testWidgets('a single matching suggestion is not repeated', (tester) async {
      await open(tester, knownEvents: ['Open 2026']);
      expect(find.byType(ActionChip), findsNothing);
    });

    testWidgets('a recorded draft keeps the video flag and scores', (
      tester,
    ) async {
      final draft = attempt(
        'draft',
        '26.1',
        DateTime(2026, 2, 27),
        time: 522,
        video: true,
      );
      final result = await open(tester, initial: draft);
      expect(find.text('LOG ATTEMPT'), findsOneWidget);
      expect(find.text('08:42'), findsOneWidget);
      expect(find.byTooltip('Delete'), findsNothing);

      await save(tester);
      final entry = saved(result);
      expect(entry.timeSeconds, 522);
      expect(entry.videoSaved, isTrue);
      expect(entry.id, isNot('draft'), reason: 'a new attempt gets its own id');
    });

    testWidgets('the date can be changed, keeping the time', (tester) async {
      final existing = attempt(
        'a1',
        '26.1',
        DateTime(2026, 2, 27, 18, 30),
        time: 560,
      );
      final result = await open(tester, existing: existing);
      await tester.ensureVisible(find.byIcon(Icons.calendar_today_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.calendar_today_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('20'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await save(tester);
      expect(saved(result).performedAt, DateTime(2026, 2, 20, 18, 30));
    });

    testWidgets('cancelling the date picker keeps the date', (tester) async {
      final existing = attempt('a1', '26.1', DateTime(2026, 2, 27), time: 1);
      final result = await open(tester, existing: existing);
      await tester.ensureVisible(find.byIcon(Icons.calendar_today_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.calendar_today_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await save(tester);
      expect(saved(result).performedAt, DateTime(2026, 2, 27));
    });

    testWidgets('delete returns the entry to delete', (tester) async {
      final existing = seed.first;
      final result = await open(tester, existing: existing);
      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      expect((result()! as QualifierDeleted).entry.id, existing.id);
    });
  });
}
