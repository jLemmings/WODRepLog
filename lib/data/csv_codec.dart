import 'dart:convert';

import '../domain/lift_stats.dart';
import '../domain/qualifiers.dart';
import '../domain/workout_models.dart';

/// Minimal RFC 4180 CSV: comma separated, fields quoted when needed, CRLF.
String encodeCsv(List<List<Object?>> rows) {
  return rows.map((row) => row.map(_encodeField).join(',')).join('\r\n');
}

String _encodeField(Object? value) {
  final text = value?.toString() ?? '';
  if (text.contains(RegExp(r'[",\r\n]'))) {
    return '"${text.replaceAll('"', '""')}"';
  }
  return text;
}

List<List<String>> decodeCsv(String input) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var inQuotes = false;
  var index = 0;
  // Skip a UTF-8 byte order mark written by spreadsheet apps.
  if (input.startsWith('﻿')) index = 1;

  void endField() {
    row.add(field.toString());
    field.clear();
  }

  void endRow() {
    endField();
    if (!(row.length == 1 && row.first.isEmpty)) rows.add(row);
    row = <String>[];
  }

  while (index < input.length) {
    final char = input[index];
    if (inQuotes) {
      if (char == '"') {
        if (index + 1 < input.length && input[index + 1] == '"') {
          field.write('"');
          index++;
        } else {
          inQuotes = false;
        }
      } else {
        field.write(char);
      }
    } else if (char == '"') {
      inQuotes = true;
    } else if (char == ',') {
      endField();
    } else if (char == '\r' || char == '\n') {
      if (char == '\r' &&
          index + 1 < input.length &&
          input[index + 1] == '\n') {
        index++;
      }
      endRow();
    } else {
      field.write(char);
    }
    index++;
  }
  if (field.isNotEmpty || row.isNotEmpty) endRow();
  return rows;
}

const liftCsvHeader = [
  'id',
  'lift',
  'weight_kg',
  'reps',
  'performed_at',
  'notes',
];

const workoutCsvHeader = [
  'id',
  'name',
  'timer_type',
  'performed_at',
  'elapsed_seconds',
  'finish_seconds',
  'rounds',
  'reps',
  'notes',
  'video_saved',
  'config_json',
];

const qualifierCsvHeader = [
  'id',
  'event',
  'workout',
  'division',
  'score_type',
  'time_seconds',
  'rounds',
  'reps',
  'load_kg',
  'tiebreak_seconds',
  'performed_at',
  'submitted',
  'video_saved',
  'notes',
];

String encodeQualifiersCsv(List<QualifierEntry> entries) {
  return encodeCsv([
    qualifierCsvHeader,
    for (final row in entries.map((entry) => entry.toRow()))
      [for (final column in qualifierCsvHeader) row[column]],
  ]);
}

String encodeLiftsCsv(List<LiftEntry> entries) {
  return encodeCsv([
    liftCsvHeader,
    for (final entry in entries)
      [
        entry.id,
        entry.liftName,
        entry.weight,
        entry.reps,
        entry.performedAt.toIso8601String(),
        entry.notes,
      ],
  ]);
}

String encodeWorkoutsCsv(List<WorkoutResult> results) {
  return encodeCsv([
    workoutCsvHeader,
    for (final result in results)
      [
        result.id,
        result.name,
        result.type.name,
        result.performedAt.toIso8601String(),
        result.elapsedSeconds,
        result.finishSeconds,
        result.rounds,
        result.reps,
        result.notes,
        result.videoSaved ? 1 : 0,
        jsonEncode(result.configuration.toJson()),
      ],
  ]);
}

/// Result of parsing an exported CSV file.
class CsvImport {
  const CsvImport({
    this.lifts = const [],
    this.workouts = const [],
    this.qualifiers = const [],
    this.skippedRows = 0,
  });

  final List<LiftEntry> lifts;
  final List<WorkoutResult> workouts;
  final List<QualifierEntry> qualifiers;
  final int skippedRows;

  bool get isEmpty => lifts.isEmpty && workouts.isEmpty && qualifiers.isEmpty;
}

/// Parses a lifts, workouts or qualifiers export, detected from the header row.
/// Throws [FormatException] when the header matches neither.
CsvImport parseExportCsv(String input) {
  final rows = decodeCsv(input);
  if (rows.isEmpty) throw const FormatException('Empty file');
  final header = rows.first.map((cell) => cell.trim()).toList();
  final body = rows.skip(1);

  Map<String, String> asMap(List<String> row) => {
    for (var i = 0; i < header.length && i < row.length; i++) header[i]: row[i],
  };

  if (_hasColumns(header, liftCsvHeader)) {
    final lifts = <LiftEntry>[];
    var skipped = 0;
    for (final row in body) {
      final map = asMap(row);
      final entry = LiftEntry.fromRow({
        'id': (map['id']?.isNotEmpty ?? false) ? map['id'] : newId(),
        'lift_name': map['lift'],
        'weight_kg': double.tryParse(map['weight_kg'] ?? ''),
        'reps': int.tryParse(map['reps'] ?? ''),
        'performed_at': map['performed_at'],
        'notes': map['notes'] ?? '',
      });
      if (entry == null || entry.weight <= 0 || entry.reps <= 0) {
        skipped++;
      } else {
        lifts.add(entry);
      }
    }
    return CsvImport(lifts: lifts, skippedRows: skipped);
  }

  if (_hasColumns(header, workoutCsvHeader)) {
    final workouts = <WorkoutResult>[];
    var skipped = 0;
    for (final row in body) {
      final map = asMap(row);
      final result = WorkoutResult.fromRow({
        'id': (map['id']?.isNotEmpty ?? false) ? map['id'] : newId(),
        'name': map['name'],
        'config_json': map['config_json'],
        'performed_at': map['performed_at'],
        'elapsed_seconds': int.tryParse(map['elapsed_seconds'] ?? ''),
        'finish_seconds': int.tryParse(map['finish_seconds'] ?? ''),
        'rounds': int.tryParse(map['rounds'] ?? ''),
        'reps': int.tryParse(map['reps'] ?? ''),
        'notes': map['notes'] ?? '',
        'video_saved': int.tryParse(map['video_saved'] ?? ''),
      });
      if (result == null) {
        skipped++;
      } else {
        workouts.add(result);
      }
    }
    return CsvImport(workouts: workouts, skippedRows: skipped);
  }

  // video_saved was added later, so older exports without it still import.
  if (_hasColumns(
    header,
    qualifierCsvHeader.where((column) => column != 'video_saved').toList(),
  )) {
    final qualifiers = <QualifierEntry>[];
    var skipped = 0;
    for (final row in body) {
      final map = asMap(row);
      final entry = QualifierEntry.fromRow({
        'id': (map['id']?.isNotEmpty ?? false) ? map['id'] : newId(),
        'event': map['event'],
        'workout': map['workout'],
        'division': map['division'],
        'score_type': map['score_type'],
        'time_seconds': int.tryParse(map['time_seconds'] ?? ''),
        'rounds': int.tryParse(map['rounds'] ?? ''),
        'reps': int.tryParse(map['reps'] ?? ''),
        'load_kg': double.tryParse(map['load_kg'] ?? ''),
        'tiebreak_seconds': int.tryParse(map['tiebreak_seconds'] ?? ''),
        'performed_at': map['performed_at'],
        'submitted': int.tryParse(map['submitted'] ?? ''),
        'video_saved': int.tryParse(map['video_saved'] ?? ''),
        'notes': map['notes'] ?? '',
      });
      if (entry == null) {
        skipped++;
      } else {
        qualifiers.add(entry);
      }
    }
    return CsvImport(qualifiers: qualifiers, skippedRows: skipped);
  }

  throw const FormatException('Unrecognized CSV header');
}

bool _hasColumns(List<String> header, List<String> required) =>
    required.every(header.contains);
