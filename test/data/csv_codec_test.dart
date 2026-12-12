import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/data/csv_codec.dart';
import 'package:wodreplog/domain/lift_stats.dart';
import 'package:wodreplog/domain/qualifiers.dart';
import 'package:wodreplog/domain/workout_models.dart';
import 'package:wodreplog/domain/workout_timer.dart';

void main() {
  test('encodes and decodes quotes, commas and newlines', () {
    final rows = [
      ['a', 'b,c', 'say "hi"'],
      ['line\nbreak', '', 'x'],
    ];
    expect(decodeCsv(encodeCsv(rows)), rows);
  });

  test('handles BOM and CRLF line endings', () {
    expect(decodeCsv('﻿a,b\r\n1,2\r\n'), [
      ['a', 'b'],
      ['1', '2'],
    ]);
  });

  test('lift export round trip', () {
    final entries = [
      LiftEntry(
        id: '1',
        liftName: 'Clean, Power',
        weight: 92.5,
        reps: 2,
        performedAt: DateTime(2026, 3, 4, 5, 6),
        notes: 'felt "fast"',
      ),
    ];
    final imported = parseExportCsv(encodeLiftsCsv(entries));
    expect(imported.skippedRows, 0);
    expect(imported.workouts, isEmpty);
    final lift = imported.lifts.single;
    expect(lift.id, '1');
    expect(lift.liftName, 'Clean, Power');
    expect(lift.weight, 92.5);
    expect(lift.reps, 2);
    expect(lift.performedAt, DateTime(2026, 3, 4, 5, 6));
    expect(lift.notes, 'felt "fast"');
  });

  test('workout export round trip', () {
    final result = WorkoutResult(
      id: 'w1',
      name: 'Tabata',
      configuration: WorkoutTimerConfiguration.tabata(
        workSeconds: 20,
        restSeconds: 10,
        rounds: 8,
      ),
      performedAt: DateTime(2026, 5, 6),
      elapsedSeconds: 230,
      reps: 87,
      videoSaved: true,
    );
    final imported = parseExportCsv(encodeWorkoutsCsv([result]));
    final restored = imported.workouts.single;
    expect(restored.configuration, result.configuration);
    expect(restored.reps, 87);
    expect(restored.rounds, isNull);
    expect(restored.videoSaved, isTrue);
  });

  test('invalid rows are skipped', () {
    const csv =
        'id,lift,weight_kg,reps,performed_at,notes\n'
        '1,Squat,100,5,2026-01-01T00:00:00.000,\n'
        '2,Squat,abc,5,2026-01-01T00:00:00.000,\n'
        '3,,100,5,2026-01-01T00:00:00.000,\n'
        '4,Squat,100,5,not a date,\n';
    final imported = parseExportCsv(csv);
    expect(imported.lifts, hasLength(1));
    expect(imported.skippedRows, 3);
  });

  test('unknown files are rejected', () {
    expect(() => parseExportCsv('foo,bar\n1,2'), throwsFormatException);
    expect(() => parseExportCsv(''), throwsFormatException);
  });

  test('qualifier export round trip', () {
    final entries = [
      QualifierEntry(
        id: '1',
        event: 'Open 2026',
        workout: '26.1',
        division: QualifierDivision.rx,
        scoreType: QualifierScoreType.time,
        performedAt: DateTime(2026, 3, 1, 18),
        reps: 214,
        tiebreakSeconds: 512,
        submitted: true,
        notes: 'Capped, "so close"',
      ),
      QualifierEntry(
        id: '2',
        event: 'Quarterfinals',
        workout: 'Event 3',
        division: QualifierDivision.scaled,
        scoreType: QualifierScoreType.load,
        performedAt: DateTime(2026, 4, 2),
        loadKg: 102.5,
      ),
    ];
    final parsed = parseExportCsv(encodeQualifiersCsv(entries));
    expect(parsed.skippedRows, 0);
    expect(parsed.qualifiers, hasLength(2));
    final capped = parsed.qualifiers.first;
    expect(capped.isCapped, isTrue);
    expect(capped.reps, 214);
    expect(capped.tiebreakSeconds, 512);
    expect(capped.submitted, isTrue);
    expect(capped.notes, 'Capped, "so close"');
    expect(parsed.qualifiers.last.loadKg, 102.5);
    expect(parsed.qualifiers.last.division, QualifierDivision.scaled);
  });

  test('qualifier exports without video_saved still import', () {
    const csv =
        'id,event,workout,division,score_type,time_seconds,rounds,reps,'
        'load_kg,tiebreak_seconds,performed_at,submitted,notes\r\n'
        '1,Open 2026,26.1,rx,reps,,,150,,,2026-03-01T00:00:00.000,1,';
    final parsed = parseExportCsv(csv);
    expect(parsed.qualifiers.single.reps, 150);
    expect(parsed.qualifiers.single.videoSaved, isFalse);
  });
}
