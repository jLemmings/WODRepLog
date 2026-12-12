import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/domain/workout_timer.dart';

void main() {
  group('WorkoutTimerConfiguration', () {
    test('total duration per type', () {
      expect(
        WorkoutTimerConfiguration.amrap(totalSeconds: 600).totalWorkoutSeconds,
        600,
      );
      expect(
        WorkoutTimerConfiguration.forTime(totalSeconds: 900)
            .totalWorkoutSeconds,
        900,
      );
      expect(
        WorkoutTimerConfiguration.emom(
          intervalSeconds: 60,
          rounds: 10,
        ).totalWorkoutSeconds,
        600,
      );
      // 8 x (20 work + 10 rest), without the trailing rest.
      expect(
        WorkoutTimerConfiguration.tabata(
          workSeconds: 20,
          restSeconds: 10,
          rounds: 8,
        ).totalWorkoutSeconds,
        230,
      );
    });

    test('rest only applies to Tabata', () {
      const emom = WorkoutTimerConfiguration(
        type: WorkoutTimerType.emom,
        workSeconds: 60,
        restSeconds: 30,
        rounds: 2,
      );
      expect(emom.hasRest, isFalse);
      expect(emom.totalWorkoutSeconds, 120);
    });

    test('JSON round trip and invalid input', () {
      final config = WorkoutTimerConfiguration.tabata(
        workSeconds: 20,
        restSeconds: 10,
        rounds: 8,
      );
      expect(WorkoutTimerConfiguration.fromJson(config.toJson()), config);
      expect(WorkoutTimerConfiguration.fromJson(null), isNull);
      expect(WorkoutTimerConfiguration.fromJson({'type': 'nope'}), isNull);
    });
  });

  group('WorkoutTimerEngine', () {
    test('AMRAP counts down to completion', () {
      final engine = WorkoutTimerEngine(
        WorkoutTimerConfiguration.amrap(totalSeconds: 60),
      );
      final start = engine.initialSnapshot();
      expect(start.phase, WorkoutTimerPhase.work);
      expect(start.phaseRemaining, 60);

      final later = engine.snapshotAt(15);
      expect(later.phaseRemaining, 45);
      expect(later.totalRemaining, 45);

      expect(engine.snapshotAt(60).isComplete, isTrue);
      expect(engine.snapshotAt(500).overallElapsed, 60);
    });

    test('EMOM advances rounds', () {
      final engine = WorkoutTimerEngine(
        WorkoutTimerConfiguration.emom(intervalSeconds: 2, rounds: 2),
      );
      expect(engine.snapshotAt(0).currentRound, 1);
      expect(engine.snapshotAt(1).phaseRemaining, 1);
      expect(engine.snapshotAt(2).currentRound, 2);
      expect(engine.snapshotAt(2).phaseRemaining, 2);
      expect(engine.snapshotAt(4).isComplete, isTrue);
    });

    test('Tabata alternates work and rest', () {
      final engine = WorkoutTimerEngine(
        WorkoutTimerConfiguration.tabata(
          workSeconds: 2,
          restSeconds: 1,
          rounds: 2,
        ),
      );
      expect(engine.snapshotAt(0).phase, WorkoutTimerPhase.work);
      expect(engine.snapshotAt(2).phase, WorkoutTimerPhase.rest);
      expect(engine.snapshotAt(2).phaseRemaining, 1);
      final second = engine.snapshotAt(3);
      expect(second.phase, WorkoutTimerPhase.work);
      expect(second.currentRound, 2);
      expect(engine.snapshotAt(5).isComplete, isTrue);
    });

    test('tick matches snapshotAt', () {
      final engine = WorkoutTimerEngine(
        WorkoutTimerConfiguration.tabata(
          workSeconds: 3,
          restSeconds: 2,
          rounds: 3,
        ),
      );
      var snapshot = engine.initialSnapshot();
      for (var second = 1; second <= 13; second++) {
        snapshot = engine.tick(snapshot);
        final direct = engine.snapshotAt(second);
        expect(snapshot.phase, direct.phase);
        expect(snapshot.phaseRemaining, direct.phaseRemaining);
        expect(snapshot.currentRound, direct.currentRound);
      }
    });
  });

  test('formatSeconds', () {
    expect(formatSeconds(0), '00:00');
    expect(formatSeconds(75), '01:15');
    expect(formatSeconds(3725), '1:02:05');
    expect(formatSeconds(-5), '00:00');
  });
}
