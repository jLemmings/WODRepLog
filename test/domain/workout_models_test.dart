import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/domain/workout_models.dart';
import 'package:wodreplog/domain/workout_timer.dart';

final fran = WorkoutTimerConfiguration.forTime(totalSeconds: 600);
final cindy = WorkoutTimerConfiguration.amrap(totalSeconds: 1200);

WorkoutResult forTime(String id, int? finish) => WorkoutResult(
  id: id,
  name: 'Fran',
  configuration: fran,
  performedAt: DateTime(2026, 1, 1),
  elapsedSeconds: finish ?? 600,
  finishSeconds: finish,
);

WorkoutResult amrap(String id, int rounds, int reps) => WorkoutResult(
  id: id,
  name: 'Cindy',
  configuration: cindy,
  performedAt: DateTime(2026, 1, 1),
  elapsedSeconds: 1200,
  rounds: rounds,
  reps: reps,
);

void main() {
  test('fastest For Time result is best, capped results are not ranked', () {
    final all = [forTime('a', 400), forTime('b', 350), forTime('c', null)];
    expect(isBestResult(all[1], all), isTrue);
    expect(isBestResult(all[0], all), isFalse);
    expect(isBestResult(all[2], all), isFalse);
  });

  test('most rounds and reps is the best AMRAP', () {
    final all = [amrap('a', 18, 4), amrap('b', 18, 10), amrap('c', 17, 14)];
    expect(isBestResult(all[1], all), isTrue);
    expect(isBestResult(all[0], all), isFalse);
  });

  test('a single result is never marked as best', () {
    final only = forTime('a', 300);
    expect(isBestResult(only, [only]), isFalse);
  });

  test('row round trip', () {
    final result = amrap(
      'x',
      12,
      3,
    ).copyWith(notes: 'Scaled', videoSaved: true);
    final restored = WorkoutResult.fromRow(result.toRow())!;
    expect(restored.id, 'x');
    expect(restored.configuration, cindy);
    expect(restored.rounds, 12);
    expect(restored.reps, 3);
    expect(restored.finishSeconds, isNull);
    expect(restored.notes, 'Scaled');
    expect(restored.videoSaved, isTrue);
  });

  test('copyWith can clear nullable scores', () {
    final cleared = forTime('a', 300).copyWith(finishSeconds: () => null);
    expect(cleared.finishSeconds, isNull);
  });

  test('benchmarks have unique ids and valid configurations', () {
    final ids = benchmarkWorkouts.map((preset) => preset.id).toSet();
    expect(ids, hasLength(benchmarkWorkouts.length));
    for (final preset in benchmarkWorkouts) {
      expect(preset.configuration.totalWorkoutSeconds, greaterThan(0));
    }
  });
}
