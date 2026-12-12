import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:async';

import 'package:wodreplog/data/repositories.dart';
import 'package:wodreplog/domain/strength_tools.dart';
import 'package:wodreplog/services/data_transfer_service.dart';
import 'package:wodreplog/ui/settings/settings_screen.dart';

import '../support/test_app.dart';

/// Replaces the share sheet and file picker.
class FakeDataTransfer extends DataTransferService {
  FakeDataTransfer(
    LiftRepository lifts,
    WorkoutRepository workouts,
    QualifierRepository qualifiers,
  ) : super(
        lifts: lifts,
        workouts: workouts,
        qualifiers: qualifiers,
        exportDirectory: () => throw UnimplementedError(),
      );

  Object? exportError;
  Object? importError;
  ImportSummary? summary;
  int exports = 0;
  Completer<void>? gate;

  @override
  Future<void> shareExport() async {
    exports++;
    await gate?.future;
    if (exportError != null) throw exportError!;
  }

  @override
  Future<ImportSummary?> pickAndImport() async {
    await gate?.future;
    if (importError != null) throw importError!;
    return summary;
  }
}

void main() {
  late FakeDataTransfer transfer;

  Future<TestApp> open(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
    String? version,
  }) async {
    final app = await createTestApp(
      tester,
      prefs: prefs,
      version: version,
      dataTransfer: (lifts, workouts, qualifiers) =>
          transfer = FakeDataTransfer(lifts, workouts, qualifiers),
    );
    await pumpScreen(tester, app, const SettingsScreen());
    return app;
  }

  testWidgets('shows the platform version', (tester) async {
    await open(tester, version: '1.4.0');
    expect(find.text('1.4.0'), findsOneWidget);
  });

  testWidgets('without a platform version falls back to the build name', (
    tester,
  ) async {
    await open(tester);
    // `flutter test` passes the pubspec version as the build name.
    const name = String.fromEnvironment('FLUTTER_BUILD_NAME');
    const number = String.fromEnvironment('FLUTTER_BUILD_NUMBER');
    final expected = name.isEmpty
        ? '–'
        : number.isEmpty
        ? name
        : '$name+$number';
    expect(find.text(expected), findsOneWidget);
  });

  testWidgets('the athlete name is saved while typing', (tester) async {
    final app = await open(tester, prefs: {'athleteName': 'Sam'});
    expect(find.widgetWithText(TextField, 'Sam'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Sam Briggs ');
    await settle(tester);
    expect(app.settings.athleteName, 'Sam Briggs');
  });

  testWidgets('language and weight unit', (tester) async {
    final app = await open(tester);

    await tapAndSettle(tester, find.text('German'));
    expect(app.settings.languageCode, 'de');
    await tapAndSettle(tester, find.text('System'));
    expect(app.settings.languageCode, isNull);

    await tapAndSettle(tester, find.text('lb'));
    expect(app.settings.weightUnit, WeightUnit.lb);
  });

  testWidgets('feature switches', (tester) async {
    final app = await open(tester);
    expect(app.settings.showStats, isFalse);
    expect(app.settings.showQualifiers, isTrue);

    await tapAndSettle(tester, find.text('Stats tab'));
    await tapAndSettle(tester, find.text('Qualifiers tab'));
    expect(app.settings.showStats, isTrue);
    expect(app.settings.showQualifiers, isFalse);
  });

  group('backup', () {
    Finder button(String label) => find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    );

    bool enabled(WidgetTester tester, String label) =>
        tester.widget<ButtonStyleButton>(button(label)).enabled;

    testWidgets('export shares the files', (tester) async {
      await open(tester);
      await tapAndSettle(tester, find.text('Export CSV'));
      expect(transfer.exports, 1);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('buttons are disabled while working', (tester) async {
      await open(tester);
      transfer.gate = Completer<void>();
      await tester.tap(find.text('Export CSV'));
      await tester.pump();
      expect(enabled(tester, 'Export CSV'), isFalse);
      expect(enabled(tester, 'Import CSV'), isFalse);

      transfer.gate!.complete();
      await settle(tester);
      expect(enabled(tester, 'Export CSV'), isTrue);
      expect(enabled(tester, 'Import CSV'), isTrue);
    });

    testWidgets('a failed export is reported', (tester) async {
      await open(tester);
      transfer.exportError = Exception('disk full');
      await tapAndSettle(tester, find.text('Export CSV'));
      expect(find.text('Export failed: Exception: disk full'), findsOneWidget);
      expect(enabled(tester, 'Export CSV'), isTrue);
    });

    testWidgets('import reports what was imported', (tester) async {
      await open(tester);
      transfer.summary = const ImportSummary(
        lifts: 3,
        workouts: 2,
        qualifiers: 1,
        skipped: 4,
      );
      await tapAndSettle(tester, find.text('Import CSV'));
      expect(
        find.text(
          'Imported 3 lifts, 2 workouts and 1 qualifier attempts '
          '(4 rows skipped).',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a cancelled import says nothing', (tester) async {
      await open(tester);
      await tapAndSettle(tester, find.text('Import CSV'));
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('an unknown file is rejected politely', (tester) async {
      await open(tester);
      transfer.importError = const FormatException('unknown header');
      await tapAndSettle(tester, find.text('Import CSV'));
      expect(find.text('This file is not a WODRepLog export.'), findsOneWidget);
    });

    testWidgets('other import errors are reported', (tester) async {
      await open(tester);
      transfer.importError = Exception('unreadable');
      await tapAndSettle(tester, find.text('Import CSV'));
      expect(find.text('Import failed: Exception: unreadable'), findsOneWidget);
    });
  });
}
