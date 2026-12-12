import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wodreplog/domain/lift_stats.dart';
import 'package:wodreplog/domain/strength_tools.dart';
import 'package:wodreplog/ui/stats/lift_chart.dart';
import 'package:wodreplog/ui/stats/lift_entry_sheet.dart';
import 'package:wodreplog/ui/stats/preset_lifts.dart';
import 'package:wodreplog/ui/stats/stats_tab.dart';
import 'package:wodreplog/ui/stats/strength_tools_screen.dart';

import '../support/test_app.dart';

void main() {
  final now = DateTime.now();

  LiftEntry lift(
    String id,
    String name,
    double kg,
    int reps,
    DateTime date, {
    String notes = '',
  }) => LiftEntry(
    id: id,
    liftName: name,
    weight: kg,
    reps: reps,
    performedAt: date,
    notes: notes,
  );

  final squats = [
    lift('s1', 'Back Squat', 100, 5, now.subtract(const Duration(days: 400))),
    lift('s2', 'Back Squat', 120, 3, now.subtract(const Duration(days: 30))),
    lift(
      's3',
      'Back Squat',
      130,
      1,
      now.subtract(const Duration(days: 2)),
      notes: 'Belt',
    ),
  ];
  final deadlift = lift(
    'd1',
    'Deadlift',
    180,
    1,
    now.subtract(const Duration(days: 5)),
  );

  test('preset lift names are unique and trimmed', () {
    expect(presetLiftNames.toSet(), hasLength(presetLiftNames.length));
    for (final name in presetLiftNames) {
      expect(name.trim(), name);
    }
    expect(presetLiftNames, contains('Back Squat'));
  });

  group('lift entry sheet', () {
    Future<LiftSheetResult? Function()> open(
      WidgetTester tester, {
      WeightUnit unit = WeightUnit.kg,
      String initialLiftName = '',
      LiftEntry? existing,
    }) async {
      final app = await createTestApp(tester);
      LiftSheetResult? result;
      await pumpScreen(
        tester,
        app,
        Launcher((context) async {
          result = await showLiftEntrySheet(
            context,
            unit: unit,
            initialLiftName: initialLiftName,
            existing: existing,
          );
        }),
      );
      await tester.tap(find.text('launch'));
      await tester.pumpAndSettle();
      return () => result;
    }

    Finder field(String label) => find.widgetWithText(TextFormField, label);

    Future<void> chooseLift(WidgetTester tester, String name) async {
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }

    testWidgets('validates every field', (tester) async {
      final result = await open(tester);
      expect(find.text('Add lift'), findsOneWidget);

      await tester.tap(find.text('Save lift'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a lift'), findsWidgets);
      expect(find.text('Enter a weight'), findsOneWidget);
      expect(find.text('Enter reps'), findsOneWidget);

      await tester.enterText(field('Weight (kg)'), '0');
      await tester.enterText(field('Reps'), 'x');
      await tester.tap(find.text('Save lift'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a weight'), findsOneWidget);
      expect(find.text('Enter reps'), findsOneWidget);
      expect(result(), isNull);
    });

    testWidgets('saves a new lift, accepting a decimal comma', (tester) async {
      final result = await open(tester);
      await chooseLift(tester, 'Back Squat');
      await tester.enterText(field('Weight (kg)'), '102,5');
      await tester.enterText(field('Reps'), '3');
      await tester.enterText(field('Notes'), ' Belt ');
      await tester.tap(find.text('Save lift'));
      await tester.pumpAndSettle();

      final saved = (result()! as LiftSaved).entry;
      expect(saved.liftName, 'Back Squat');
      expect(saved.weight, 102.5);
      expect(saved.reps, 3);
      expect(saved.notes, 'Belt');
      expect(saved.id, isNotEmpty);
    });

    testWidgets('pounds are stored as kilograms', (tester) async {
      final result = await open(
        tester,
        unit: WeightUnit.lb,
        initialLiftName: 'Deadlift',
      );
      await tester.enterText(field('Weight (lb)'), '225');
      await tester.enterText(field('Reps'), '1');
      await tester.tap(find.text('Save lift'));
      await tester.pumpAndSettle();

      final saved = (result()! as LiftSaved).entry;
      expect(saved.liftName, 'Deadlift');
      expect(saved.weight, closeTo(102.06, 0.01));
    });

    testWidgets('a custom lift name is offered alongside the presets', (
      tester,
    ) async {
      await open(tester, initialLiftName: 'Atlas Stone Load');
      expect(find.text('Atlas Stone Load'), findsOneWidget);
    });

    testWidgets('edits keep the id; delete is offered', (tester) async {
      final existing = lift('e1', 'Back Squat', 100, 5, DateTime(2026, 1, 3));
      final result = await open(
        tester,
        unit: WeightUnit.lb,
        existing: existing,
      );
      expect(find.text('Edit lift'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '220.46'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '5'), findsOneWidget);

      await tester.enterText(field('Reps'), '6');
      await tester.tap(find.text('Save lift'));
      await tester.pumpAndSettle();
      final saved = (result()! as LiftSaved).entry;
      expect(saved.id, 'e1');
      expect(saved.reps, 6);
      // Unchanged weight: stored kilograms are kept exactly, not re-derived
      // from the rounded pounds shown.
      expect(saved.weight, 100);
      expect(saved.performedAt, DateTime(2026, 1, 3));
    });

    testWidgets('delete returns a delete request', (tester) async {
      final result = await open(
        tester,
        existing: lift('e1', 'Back Squat', 100, 5, DateTime(2026, 1, 3)),
      );
      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      expect((result()! as LiftDeleted).id, 'e1');
    });

    testWidgets('the date can be changed', (tester) async {
      final result = await open(
        tester,
        existing: lift('e1', 'Back Squat', 100, 5, DateTime(2026, 1, 3, 18)),
      );
      await tester.tap(find.byIcon(Icons.calendar_today_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save lift'));
      await tester.pumpAndSettle();
      // The time of day is kept.
      expect(
        (result()! as LiftSaved).entry.performedAt,
        DateTime(2026, 1, 10, 18),
      );
    });
  });

  group('stats tab', () {
    Future<TestApp> open(
      WidgetTester tester, {
      List<LiftEntry> lifts = const [],
      Map<String, Object> prefs = const {},
    }) async {
      final app = await createTestApp(
        tester,
        prefs: prefs,
        seed: (app) => app.lifts.saveAll(lifts),
      );
      await pumpScreen(tester, app, const Scaffold(body: StatsTab()));
      return app;
    }

    testWidgets('empty state offers to add a lift', (tester) async {
      await open(tester);
      expect(find.text('No lifts recorded yet'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Add lift'), findsOneWidget);
    });

    testWidgets('shows the PR, history and new-PR tags', (tester) async {
      await open(tester, lifts: [...squats, deadlift]);

      // Lifts are listed alphabetically; the first is selected. The PR is
      // the best estimated 1RM: 120 × 3 (132) beats a 130 single.
      expect(find.text('CURRENT PR'), findsOneWidget);
      expect(find.text('120 kg × 3'), findsOneWidget);
      expect(find.text('e1RM 132 kg'), findsOneWidget);
      expect(find.text('1 × 130 kg'), findsOneWidget);
      expect(find.text('3 × 120 kg'), findsOneWidget);
      expect(find.text('5 × 100 kg'), findsOneWidget);
      expect(find.textContaining('Belt'), findsOneWidget);
      // 100×5 (the first) and 120×3 beat earlier bests; 130×1 does not.
      expect(find.text('NEW PR'), findsNWidgets(2));
      final notPr = tester.getCenter(find.text('1 × 130 kg')).dy;
      for (final tag in tester.widgetList<Text>(find.text('NEW PR'))) {
        expect(
          (tester.getCenter(find.byWidget(tag)).dy - notPr).abs(),
          greaterThan(30),
        );
      }
    });

    testWidgets('selecting and searching lifts', (tester) async {
      await open(tester, lifts: [...squats, deadlift]);

      await tapAndSettle(tester, find.text('Deadlift'));
      expect(find.text('180 kg × 1'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('lift-search-field')),
        'squat',
      );
      await tester.pumpAndSettle();
      expect(find.text('Deadlift'), findsNothing);
      expect(find.text('Back Squat'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('lift-search-field')),
        'bench',
      );
      await tester.pumpAndSettle();
      expect(find.text('No matching lifts'), findsOneWidget);

      await tapAndSettle(tester, find.byTooltip('Clear search'));
      expect(find.text('Deadlift'), findsOneWidget);
    });

    testWidgets('the range limits the chart and history', (tester) async {
      await open(tester, lifts: squats);
      expect(find.text('5 × 100 kg'), findsOneWidget);

      await tapAndSettle(tester, find.text('1 year'));
      expect(find.text('5 × 100 kg'), findsNothing);
      expect(find.text('3 × 120 kg'), findsOneWidget);

      await tapAndSettle(tester, find.text('3 months'));
      expect(find.text('3 × 120 kg'), findsOneWidget);

      await tapAndSettle(tester, find.text('All'));
      expect(find.text('5 × 100 kg'), findsOneWidget);
    });

    testWidgets('weights follow the unit setting', (tester) async {
      await open(tester, lifts: [deadlift], prefs: {'weightUnit': 'lb'});
      expect(find.text('396.83 lb × 1'), findsOneWidget);
    });

    testWidgets('adding a lift saves and selects it', (tester) async {
      final app = await open(tester, lifts: [deadlift]);

      await tapAndSettle(tester, find.byTooltip('Add lift'));
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Front Squat').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Weight (kg)'),
        '90',
      );
      await tester.enterText(find.widgetWithText(TextFormField, 'Reps'), '2');
      await tapAndSettle(tester, find.text('Save lift'));

      expect(find.text('90 kg × 2'), findsOneWidget);
      expect(await tester.runAsync(app.lifts.all), hasLength(2));
    });

    testWidgets('a history entry can be deleted', (tester) async {
      final app = await open(tester, lifts: squats);

      await tapAndSettle(tester, find.text('3 × 120 kg'));
      await tapAndSettle(tester, find.byTooltip('Delete'));
      expect(find.text('Delete this lift entry?'), findsOneWidget);
      await tapAndSettle(tester, find.text('Delete').last);

      expect(find.text('3 × 120 kg'), findsNothing);
      expect(await tester.runAsync(app.lifts.all), hasLength(2));
    });

    testWidgets('opens the strength tools for the selected lift', (
      tester,
    ) async {
      await open(tester, lifts: [...squats, deadlift]);
      await tapAndSettle(tester, find.text('Percentages & plates'));

      final screen = tester.widget<StrengthToolsScreen>(
        find.byType(StrengthToolsScreen),
      );
      expect(screen.liftName, 'Back Squat');
      expect(screen.entries, hasLength(3));
      expect(find.text('BACK SQUAT'), findsOneWidget);
    });
  });

  group('strength tools', () {
    Future<void> open(
      WidgetTester tester,
      List<LiftEntry> entries, {
      Map<String, Object> prefs = const {},
    }) async {
      final app = await createTestApp(tester, prefs: prefs);
      await pumpScreen(
        tester,
        app,
        StrengthToolsScreen(liftName: 'Back Squat', entries: entries),
      );
    }

    testWidgets('percentages of the estimated 1RM', (tester) async {
      await open(tester, squats);
      // Best e1RM: 120 × 3 → 132 kg.
      expect(find.text('PERCENTAGES OF 132 KG'), findsOneWidget);
      expect(find.text('100 %'), findsOneWidget);
      expect(find.text('132 kg'), findsOneWidget);
      expect(find.text('50 %'), findsOneWidget);
      expect(find.text('66 kg'), findsOneWidget);
    });

    testWidgets('best weight per rep count', (tester) async {
      await open(tester, squats);
      expect(find.text('1RM'), findsOneWidget);
      expect(find.textContaining('130 kg ·'), findsOneWidget);
      expect(find.text('3RM'), findsOneWidget);
      expect(find.text('5RM'), findsOneWidget);
      expect(find.text('6RM'), findsNothing);
    });

    testWidgets('plate calculator', (tester) async {
      await open(tester, squats);
      final target = find.widgetWithText(TextField, 'Target (kg)');

      expect(
        find.text('Enter a target weight to see the plates for each side.'),
        findsOneWidget,
      );

      await tester.enterText(target, '15');
      await tester.pump();
      expect(find.text('The target is lighter than the bar.'), findsOneWidget);

      await tester.enterText(target, '20');
      await tester.pump();
      expect(find.text('Empty bar'), findsOneWidget);

      await tester.enterText(target, '102,5');
      await tester.pump();
      expect(find.text('Per side: 25 + 15 + 1.25'), findsOneWidget);

      await tester.enterText(target, '100.3');
      await tester.pump();
      expect(find.text('Closest possible load: 100 kg'), findsOneWidget);
    });

    testWidgets('a lighter bar changes the plates', (tester) async {
      await open(tester, squats);
      await tester.enterText(
        find.widgetWithText(TextField, 'Target (kg)'),
        '60',
      );
      await tester.tap(find.text('20 kg bar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15 kg bar').last);
      await tester.pumpAndSettle();
      expect(find.text('Per side: 20 + 2.5'), findsOneWidget);
    });

    testWidgets('pounds use pound bars and plates', (tester) async {
      await open(tester, squats, prefs: {'weightUnit': 'lb'});
      expect(find.text('45 lb bar'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Target (lb)'),
        '225',
      );
      await tester.pump();
      expect(find.text('Per side: 55 + 35'), findsOneWidget);
    });

    testWidgets('no entries shows zeros instead of failing', (tester) async {
      await open(tester, const []);
      expect(find.text('PERCENTAGES OF 0 KG'), findsOneWidget);
    });
  });

  group('lift chart', () {
    Future<void> pumpChart(WidgetTester tester, List<LiftEntry> entries) async {
      final app = await createTestApp(tester);
      await pumpScreen(
        tester,
        app,
        Scaffold(
          body: LiftChart(
            entries: entries,
            unit: WeightUnit.kg,
            color: Colors.orange,
            emptyMessage: 'Need more',
          ),
        ),
      );
    }

    testWidgets('needs two entries', (tester) async {
      await pumpChart(tester, squats.take(1).toList());
      expect(find.text('Need more'), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets('labels the highest and lowest e1RM', (tester) async {
      await pumpChart(tester, squats);
      expect(find.text('Need more'), findsNothing);
      // 100×5 → 116.67, 120×3 → 132, 130×1 → 130.
      expect(find.text('132'), findsOneWidget);
      expect(find.text('116.67'), findsOneWidget);
    });

    testWidgets('equal values still draw', (tester) async {
      final flat = [
        lift('a', 'Back Squat', 100, 1, DateTime(2026)),
        lift('b', 'Back Squat', 100, 1, DateTime(2026, 2)),
      ];
      await pumpChart(tester, flat);
      expect(find.text('100'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });
}
