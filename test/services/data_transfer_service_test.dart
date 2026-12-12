import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wodreplog/data/csv_codec.dart';
import 'package:wodreplog/data/repositories.dart';
import 'package:wodreplog/domain/lift_stats.dart';
import 'package:wodreplog/domain/qualifiers.dart';
import 'package:wodreplog/domain/workout_models.dart';
import 'package:wodreplog/domain/workout_timer.dart';
import 'package:wodreplog/services/data_transfer_service.dart';

import '../support/test_database.dart';

void main() {
  late Database db;
  late Directory temp;
  late LiftRepository lifts;
  late WorkoutRepository workouts;
  late QualifierRepository qualifiers;
  late DataTransferService service;

  setUp(() async {
    db = await openTestDatabase();
    temp = await Directory.systemTemp.createTemp('wodreplog_export');
    lifts = LiftRepository(db);
    workouts = WorkoutRepository(db);
    qualifiers = QualifierRepository(db);
    service = DataTransferService(
      lifts: lifts,
      workouts: workouts,
      qualifiers: qualifiers,
      // A folder that does not exist yet.
      exportDirectory: () async => Directory(p.join(temp.path, 'export')),
    );
  });

  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  final lift = LiftEntry(
    id: 'l1',
    liftName: 'Back Squat',
    weight: 140,
    reps: 3,
    performedAt: DateTime(2026, 1, 5, 18),
    notes: 'belt, "fast"',
  );
  final result = WorkoutResult(
    id: 'w1',
    name: 'Fran',
    configuration: WorkoutTimerConfiguration.forTime(totalSeconds: 600),
    performedAt: DateTime(2026, 1, 6),
    elapsedSeconds: 272,
    finishSeconds: 272,
  );
  final attempt = QualifierEntry(
    id: 'q1',
    event: 'Open 2026',
    workout: '26.1',
    division: QualifierDivision.scaled,
    scoreType: QualifierScoreType.roundsReps,
    performedAt: DateTime(2026, 2, 27),
    rounds: 7,
    reps: 3,
    submitted: true,
  );

  test('export writes one dated CSV per data type', () async {
    await lifts.save(lift);
    await workouts.saveResult(result);
    await qualifiers.save(attempt);

    final files = await service.writeExportFiles();

    final date = DateTime.now().toIso8601String().substring(0, 10);
    expect(files.map((file) => p.basename(file.path)), [
      'wodreplog_lifts_$date.csv',
      'wodreplog_workouts_$date.csv',
      'wodreplog_qualifiers_$date.csv',
    ]);
    for (final file in files) {
      expect(file.existsSync(), isTrue);
    }
    expect(await files[0].readAsString(), contains('Back Squat'));
    expect(await files[1].readAsString(), contains('Fran'));
    expect(await files[2].readAsString(), contains('26.1'));
  });

  test('an empty database still exports headers only', () async {
    final files = await service.writeExportFiles();
    for (final file in files) {
      final lines = (await file.readAsString())
          .split(RegExp(r'\r?\n'))
          .where((line) => line.isNotEmpty);
      expect(lines, hasLength(1));
    }
  });

  test('exported files import back into an empty database', () async {
    await lifts.save(lift);
    await workouts.saveResult(result);
    await qualifiers.save(attempt);
    final files = await service.writeExportFiles();
    final contents = [for (final file in files) await file.readAsString()];

    await lifts.delete(lift.id);
    await workouts.deleteResult(result.id);
    await qualifiers.delete(attempt.id);

    final liftSummary = await service.importCsv(contents[0]);
    expect(
      (liftSummary.lifts, liftSummary.workouts, liftSummary.qualifiers),
      (1, 0, 0),
    );
    final workoutSummary = await service.importCsv(contents[1]);
    expect(workoutSummary.workouts, 1);
    final qualifierSummary = await service.importCsv(contents[2]);
    expect(qualifierSummary.qualifiers, 1);

    final restoredLift = (await lifts.all()).single;
    expect(restoredLift.notes, 'belt, "fast"');
    expect(restoredLift.weight, 140);
    expect((await workouts.results()).single.finishSeconds, 272);
    final restored = (await qualifiers.all()).single;
    expect(restored.division, QualifierDivision.scaled);
    expect(restored.submitted, isTrue);
  });

  test('import replaces entries with the same id', () async {
    await lifts.save(lift);
    final csv = encodeLiftsCsv([lift.copyWith(weight: 150)]);
    await service.importCsv(csv);
    final all = await lifts.all();
    expect(all, hasLength(1));
    expect(all.single.weight, 150);
  });

  test('import counts skipped rows', () async {
    final csv = '${encodeLiftsCsv([lift])}\nbroken,row\n';
    final summary = await service.importCsv(csv);
    expect(summary.lifts, 1);
    expect(summary.skipped, 1);
  });

  test('unknown files are rejected', () async {
    expect(
      () => service.importCsv('name,age\nSam,30\n'),
      throwsA(isA<FormatException>()),
    );
  });
}
