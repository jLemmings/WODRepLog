import 'workout_timer.dart';

enum TimerCue {
  /// Short beep: each second of the start countdown.
  countdownTick,

  /// Long beep: the workout starts.
  go,

  /// Short beep: 3, 2, 1 before the current phase ends.
  phaseWarning,

  /// Long beep: a new work interval starts.
  workStart,

  /// Medium beep: a rest interval starts.
  restStart,

  /// Double beep: half of a single-phase workout is done.
  halfway,

  /// Long beep: the workout is over.
  finish,
}

/// Seconds before the end of a phase that get a warning beep.
const int phaseWarningSeconds = 3;

/// Cues to play when the workout clock reaches [second] (1-based: the cue
/// for second N plays when N seconds have elapsed).
List<TimerCue> cuesAtSecond(WorkoutTimerConfiguration config, int second) {
  if (second <= 0) return const [];
  final engine = WorkoutTimerEngine(config);
  final total = config.totalWorkoutSeconds;
  if (second > total) return const [];

  final current = engine.snapshotAt(second);
  if (current.isComplete) return const [TimerCue.finish];

  final previous = engine.snapshotAt(second - 1);
  final cues = <TimerCue>[];

  final phaseChanged =
      current.phase != previous.phase ||
      current.currentRound != previous.currentRound;
  if (phaseChanged) {
    cues.add(
      current.phase == WorkoutTimerPhase.rest
          ? TimerCue.restStart
          : TimerCue.workStart,
    );
  } else if (current.phaseRemaining <= phaseWarningSeconds &&
      current.phaseDuration > phaseWarningSeconds + 2) {
    cues.add(TimerCue.phaseWarning);
  }

  if (!config.hasRounds && total >= 120 && second == total ~/ 2) {
    cues.add(TimerCue.halfway);
  }
  return cues;
}

/// Cues for the start countdown when [remaining] seconds are left
/// (0 means the workout just started).
List<TimerCue> countdownCues(int remaining) {
  if (remaining < 0) return const [];
  return [remaining == 0 ? TimerCue.go : TimerCue.countdownTick];
}
