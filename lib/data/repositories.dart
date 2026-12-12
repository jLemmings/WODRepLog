import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../domain/lift_stats.dart';
import '../domain/qualifiers.dart';
import '../domain/workout_models.dart';

/// Lift entries. Notifies listeners after every change.
class LiftRepository extends ChangeNotifier {
  LiftRepository(this._db);

  final Database _db;

  Future<List<LiftEntry>> all() async {
    final rows = await _db.query('lift_entries', orderBy: 'performed_at ASC');
    return rows.map(LiftEntry.fromRow).nonNulls.toList();
  }

  Future<void> save(LiftEntry entry) async {
    await _db.insert(
      'lift_entries',
      entry.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    notifyListeners();
  }

  Future<void> saveAll(Iterable<LiftEntry> entries) async {
    await _db.transaction((txn) async {
      final batch = txn.batch();
      for (final entry in entries) {
        batch.insert(
          'lift_entries',
          entry.toRow(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
    notifyListeners();
  }

  Future<void> delete(String id) async {
    await _db.delete('lift_entries', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  Future<int> count() async {
    final result = await _db.rawQuery('SELECT COUNT(*) AS n FROM lift_entries');
    return (result.first['n'] as num?)?.toInt() ?? 0;
  }
}

/// Workout results and user presets. Notifies listeners after every change.
class WorkoutRepository extends ChangeNotifier {
  WorkoutRepository(this._db);

  final Database _db;

  Future<List<WorkoutResult>> results() async {
    final rows = await _db.query(
      'workout_results',
      orderBy: 'performed_at DESC',
    );
    return rows.map(WorkoutResult.fromRow).nonNulls.toList();
  }

  Future<void> saveResult(WorkoutResult result) async {
    await _db.insert(
      'workout_results',
      result.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    notifyListeners();
  }

  Future<void> saveResults(Iterable<WorkoutResult> results) async {
    await _db.transaction((txn) async {
      final batch = txn.batch();
      for (final result in results) {
        batch.insert(
          'workout_results',
          result.toRow(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
    notifyListeners();
  }

  Future<void> deleteResult(String id) async {
    await _db.delete('workout_results', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  Future<List<WorkoutPreset>> presets() async {
    final rows = await _db.query('workout_presets', orderBy: 'name ASC');
    return rows.map(WorkoutPreset.fromRow).nonNulls.toList();
  }

  Future<void> savePreset(WorkoutPreset preset) async {
    await _db.insert(
      'workout_presets',
      preset.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    notifyListeners();
  }

  Future<void> deletePreset(String id) async {
    await _db.delete('workout_presets', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }
}

/// Qualification workout attempts. Notifies listeners after every change.
class QualifierRepository extends ChangeNotifier {
  QualifierRepository(this._db);

  final Database _db;

  /// Newest first.
  Future<List<QualifierEntry>> all() async {
    final rows = await _db.query(
      'qualifier_entries',
      orderBy: 'performed_at DESC',
    );
    return rows.map(QualifierEntry.fromRow).nonNulls.toList();
  }

  Future<void> save(QualifierEntry entry) async {
    await _db.insert(
      'qualifier_entries',
      entry.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    notifyListeners();
  }

  Future<void> saveAll(Iterable<QualifierEntry> entries) async {
    await _db.transaction((txn) async {
      final batch = txn.batch();
      for (final entry in entries) {
        batch.insert(
          'qualifier_entries',
          entry.toRow(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
    notifyListeners();
  }

  Future<void> delete(String id) async {
    await _db.delete('qualifier_entries', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }
}

/// Moves lift entries from the old SharedPreferences JSON string into the
/// database once. The old value is kept under a backup key, not deleted.
Future<int> importLegacyLiftEntries({
  required SharedPreferences preferences,
  required LiftRepository lifts,
}) async {
  const legacyKey = 'liftStatsEntries';
  const backupKey = 'liftStatsEntriesBackup';
  final encoded = preferences.getString(legacyKey);
  if (encoded == null || encoded.isEmpty) return 0;

  List<LiftEntry> entries;
  try {
    final decoded = jsonDecode(encoded);
    final parsed = decoded is List
        ? decoded
              .whereType<Map<String, Object?>>()
              .map(LiftEntry.fromJson)
              .where((entry) => entry.liftName.trim().isNotEmpty)
              .toList()
        : <LiftEntry>[];
    final batchId = newId();
    entries = [
      for (final (index, entry) in parsed.indexed)
        entry.id.isEmpty
            ? LiftEntry(
                id: '$batchId-$index',
                liftName: entry.liftName,
                weight: entry.weight,
                reps: entry.reps,
                performedAt: entry.performedAt,
              )
            : entry,
    ];
  } on FormatException {
    entries = const [];
  }

  await lifts.saveAll(entries);
  await preferences.setString(backupKey, encoded);
  await preferences.remove(legacyKey);
  return entries.length;
}
