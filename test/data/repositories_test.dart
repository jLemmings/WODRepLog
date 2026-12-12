import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wodreplog/data/app_database.dart';
import 'package:wodreplog/data/repositories.dart';
import 'package:wodreplog/domain/lift_stats.dart';
import 'package:wodreplog/domain/qualifiers.dart';
import 'package:wodreplog/domain/workout_models.dart';
import 'package:wodreplog/domain/workout_timer.dart';

import '../support/test_database.dart';

void main() {
  late Database db;

  setUp(() async => db = await openTestDatabase());
  tearDown(() => db.close());

  test('migrations create the schema at the current version', () async {
    expect(await db.getVersion(), databaseSchemaVersion);
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    expect(
      tables.map((row) => row['name']),
      containsAll([
        'lift_entries',
        'workout_results',
        'workout_presets',
        'qualifier_entries',
      ]),
    );
  });

  test('lift save, update, delete', () async {
    final repo = LiftRepository(db);
    var notifications = 0;
    repo.addListener(() => notifications++);

    final entry = LiftEntry(
      id: 'a',
      liftName: 'Deadlift',
      weight: 140,
      reps: 3,
      performedAt: DateTime(2026, 2, 1),
    );
    await repo.save(entry);
    await repo.save(entry.copyWith(weight: 145, notes: 'belt'));
    final all = await repo.all();
    expect(all, hasLength(1));
    expect(all.single.weight, 145);
    expect(all.single.notes, 'belt');

    await repo.delete('a');
    expect(await repo.count(), 0);
    expect(notifications, 3);
  });

  test('workout results and presets', () async {
    final repo = WorkoutRepository(db);
    WorkoutResult cindy(String id, DateTime performedAt) => WorkoutResult(
      id: id,
      name: 'Cindy',
      configuration: WorkoutTimerConfiguration.amrap(totalSeconds: 1200),
      performedAt: performedAt,
      elapsedSeconds: 1200,
      rounds: 20,
      reps: 5,
    );
    await repo.saveResults([
      cindy('r0', DateTime(2025, 1, 1)),
      cindy('r1', DateTime(2026, 2, 1)),
    ]);
    final results = await repo.results();
    expect(results.map((r) => r.id), ['r1', 'r0']);

    await repo.deleteResult('r0');
    expect(await repo.results(), hasLength(1));

    const preset = WorkoutPreset(
      id: 'p1',
      name: 'Monday EMOM',
      description: '',
      configuration: WorkoutTimerConfiguration(
        type: WorkoutTimerType.emom,
        workSeconds: 60,
        rounds: 12,
      ),
    );
    await repo.savePreset(preset);
    final presets = await repo.presets();
    expect(presets.single.name, 'Monday EMOM');
    expect(presets.single.configuration, preset.configuration);
    await repo.deletePreset('p1');
    expect(await repo.presets(), isEmpty);
  });

  test('legacy SharedPreferences lifts move into the database once', () async {
    SharedPreferences.setMockInitialValues({
      'liftStatsEntries': jsonEncode([
        {
          'id': 'old',
          'liftName': 'Snatch',
          'weight': 60,
          'reps': 1,
          'performedAt': '2024-05-01T00:00:00.000',
        },
        {
          'liftName': 'Clean',
          'weight': 80,
          'reps': 2,
          'performedAt': '2024-05-02T00:00:00.000',
        },
        {'liftName': '', 'weight': 1, 'reps': 1},
      ]),
    });
    final preferences = await SharedPreferences.getInstance();
    final repo = LiftRepository(db);

    expect(
      await importLegacyLiftEntries(preferences: preferences, lifts: repo),
      2,
    );
    final names = (await repo.all()).map((e) => e.liftName).toSet();
    expect(names, {'Snatch', 'Clean'});
    expect(preferences.getString('liftStatsEntries'), isNull);
    expect(preferences.getString('liftStatsEntriesBackup'), isNotNull);

    // Running again is a no-op.
    expect(
      await importLegacyLiftEntries(preferences: preferences, lifts: repo),
      0,
    );
    expect(await repo.count(), 2);
  });

  test('qualifier save, update, delete', () async {
    final repo = QualifierRepository(db);
    final entry = QualifierEntry(
      id: 'q',
      event: 'Open 2026',
      workout: '26.1',
      division: QualifierDivision.scaled,
      scoreType: QualifierScoreType.roundsReps,
      performedAt: DateTime(2026, 3, 1),
      rounds: 7,
      reps: 12,
      tiebreakSeconds: 410,
    );
    await repo.save(entry);
    await repo.save(entry.copyWith(submitted: true));
    final all = await repo.all();
    expect(all, hasLength(1));
    expect(all.single.submitted, isTrue);
    expect(all.single.rounds, 7);
    expect(all.single.tiebreakSeconds, 410);

    await repo.delete('q');
    expect(await repo.all(), isEmpty);
  });

  test(
    'upgrading a version 1 database keeps data and adds qualifiers',
    () async {
      final dir = await Directory.systemTemp.createTemp('wodreplog_migration');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/v1.db';
      final factory = databaseFactoryFfiNoIsolate;

      final v1 = await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) => db.execute('''
          CREATE TABLE lift_entries (
            id TEXT PRIMARY KEY,
            lift_name TEXT NOT NULL,
            weight_kg REAL NOT NULL,
            reps INTEGER NOT NULL,
            performed_at TEXT NOT NULL,
            notes TEXT NOT NULL DEFAULT ''
          )
        '''),
        ),
      );
      await v1.insert('lift_entries', {
        'id': 'old',
        'lift_name': 'Snatch',
        'weight_kg': 70.0,
        'reps': 1,
        'performed_at': DateTime(2025, 1, 1).toIso8601String(),
      });
      await v1.close();

      final upgraded = await openAppDatabase(factory: factory, path: path);
      addTearDown(upgraded.close);
      expect(await upgraded.getVersion(), databaseSchemaVersion);
      expect(await LiftRepository(upgraded).count(), 1);
      final qualifiers = QualifierRepository(upgraded);
      expect(await qualifiers.all(), isEmpty);
      // The video_saved column from version 3 is there.
      await qualifiers.save(
        QualifierEntry(
          id: 'v',
          event: 'Open 2026',
          workout: '26.1',
          division: QualifierDivision.rx,
          scoreType: QualifierScoreType.reps,
          performedAt: DateTime(2026, 3, 1),
          reps: 150,
          videoSaved: true,
        ),
      );
      expect((await qualifiers.all()).single.videoSaved, isTrue);
    },
  );
}
