import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/domain/timer_cues.dart';
import 'package:wodreplog/domain/workout_timer.dart';

void main() {
  test('AMRAP warns before the end, marks halfway and finishes', () {
    final config = WorkoutTimerConfiguration.amrap(totalSeconds: 600);
    expect(cuesAtSecond(config, 1), isEmpty);
    expect(cuesAtSecond(config, 300), [TimerCue.halfway]);
    expect(cuesAtSecond(config, 596), isEmpty);
    expect(cuesAtSecond(config, 597), [TimerCue.phaseWarning]);
    expect(cuesAtSecond(config, 599), [TimerCue.phaseWarning]);
    expect(cuesAtSecond(config, 600), [TimerCue.finish]);
    expect(cuesAtSecond(config, 601), isEmpty);
  });

  test('short workouts have no halfway cue', () {
    final config = WorkoutTimerConfiguration.amrap(totalSeconds: 60);
    expect(cuesAtSecond(config, 30), isEmpty);
  });

  test('EMOM signals each new interval', () {
    final config = WorkoutTimerConfiguration.emom(
      intervalSeconds: 60,
      rounds: 3,
    );
    expect(cuesAtSecond(config, 57), [TimerCue.phaseWarning]);
    expect(cuesAtSecond(config, 60), [TimerCue.workStart]);
    expect(cuesAtSecond(config, 120), [TimerCue.workStart]);
    expect(cuesAtSecond(config, 180), [TimerCue.finish]);
    // No halfway cue for interval formats.
    expect(cuesAtSecond(config, 90), isEmpty);
  });

  test('Tabata signals rest and work', () {
    final config = WorkoutTimerConfiguration.tabata(
      workSeconds: 20,
      restSeconds: 10,
      rounds: 2,
    );
    expect(cuesAtSecond(config, 17), [TimerCue.phaseWarning]);
    expect(cuesAtSecond(config, 20), [TimerCue.restStart]);
    // A 10 s rest is long enough for warnings.
    expect(cuesAtSecond(config, 27), [TimerCue.phaseWarning]);
    expect(cuesAtSecond(config, 30), [TimerCue.workStart]);
    expect(cuesAtSecond(config, 50), [TimerCue.finish]);
  });

  test('countdown cues', () {
    expect(countdownCues(3), [TimerCue.countdownTick]);
    expect(countdownCues(0), [TimerCue.go]);
    expect(countdownCues(-1), isEmpty);
  });
}
