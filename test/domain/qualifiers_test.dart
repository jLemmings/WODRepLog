import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/domain/qualifiers.dart';

QualifierEntry attempt(
  String id, {
  QualifierScoreType type = QualifierScoreType.time,
  String workout = '26.1',
  QualifierDivision division = QualifierDivision.rx,
  int? time,
  int? rounds,
  int? reps,
  double? load,
  int? tiebreak,
}) {
  return QualifierEntry(
    id: id,
    event: 'Open 2026',
    workout: workout,
    division: division,
    scoreType: type,
    performedAt: DateTime(2026, 3, 1),
    timeSeconds: time,
    rounds: rounds,
    reps: reps,
    loadKg: load,
    tiebreakSeconds: tiebreak,
  );
}

void main() {
  group('compareQualifierScores', () {
    int cmp(QualifierEntry a, QualifierEntry b) =>
        compareQualifierScores(a, b).sign;

    test('time: faster wins, finished beats capped, more reps at cap wins', () {
      expect(cmp(attempt('a', time: 500), attempt('b', time: 520)), -1);
      expect(cmp(attempt('a', time: 900), attempt('b', reps: 200)), -1);
      expect(cmp(attempt('a', reps: 150), attempt('b', reps: 180)), 1);
    });

    test('reps, rounds + reps and load: more wins', () {
      const reps = QualifierScoreType.reps;
      const rr = QualifierScoreType.roundsReps;
      const load = QualifierScoreType.load;
      expect(
        cmp(
          attempt('a', type: reps, reps: 210),
          attempt('b', type: reps, reps: 200),
        ),
        -1,
      );
      expect(
        cmp(
          attempt('a', type: rr, rounds: 5, reps: 3),
          attempt('b', type: rr, rounds: 4, reps: 30),
        ),
        -1,
      );
      expect(
        cmp(
          attempt('a', type: rr, rounds: 5, reps: 3),
          attempt('b', type: rr, rounds: 5, reps: 9),
        ),
        1,
      );
      expect(
        cmp(
          attempt('a', type: load, load: 100),
          attempt('b', type: load, load: 102.5),
        ),
        1,
      );
    });

    test('a lower tiebreak decides a tie', () {
      const reps = QualifierScoreType.reps;
      expect(
        cmp(
          attempt('a', type: reps, reps: 200, tiebreak: 400),
          attempt('b', type: reps, reps: 200, tiebreak: 380),
        ),
        1,
      );
    });
  });

  test(
    'best attempt is marked per workout and division, only with a choice',
    () {
      final best = bestQualifierAttempts([
        attempt('a', time: 600),
        attempt('b', time: 560),
        attempt('c', time: 500, division: QualifierDivision.scaled),
        attempt('d', time: 700, workout: '26.2'),
      ]);
      expect(best, {'b'});
    },
  );

  test('parseDuration', () {
    expect(parseDuration('12:34'), 754);
    expect(parseDuration('1:02:03'), 3723);
    expect(parseDuration('95'), 95);
    expect(parseDuration(' 0:05 '), 5);
    expect(parseDuration('12:3'), isNull);
    expect(parseDuration('12:60'), isNull);
    expect(parseDuration('abc'), isNull);
    expect(parseDuration(''), isNull);
  });

  test('row round trip and validation', () {
    final entry = attempt('a', reps: 180).copyWith(submitted: true);
    final restored = QualifierEntry.fromRow(entry.toRow())!;
    expect(restored.isCapped, isTrue);
    expect(restored.reps, 180);
    expect(restored.submitted, isTrue);
    expect(restored.division, QualifierDivision.rx);

    // A load score without a load is rejected.
    expect(
      QualifierEntry.fromRow(
        attempt('b', type: QualifierScoreType.load).toRow(),
      ),
      isNull,
    );
  });
}
