import 'dart:math' as math;

enum WorkoutTimerType { emom, amrap, forTime, tabata }

enum WorkoutTimerPhase { work, rest, complete }

/// Immutable description of a workout timer.
///
/// * AMRAP and For Time use a single phase of [workSeconds] (the duration or
///   time cap).
/// * EMOM repeats [workSeconds] for [rounds].
/// * Tabata alternates [workSeconds] and [restSeconds] for [rounds]; the last
///   round has no trailing rest.
class WorkoutTimerConfiguration {
  const WorkoutTimerConfiguration({
    required this.type,
    required this.workSeconds,
    this.restSeconds = 0,
    this.rounds = 0,
  });

  factory WorkoutTimerConfiguration.amrap({required int totalSeconds}) {
    return WorkoutTimerConfiguration(
      type: WorkoutTimerType.amrap,
      workSeconds: totalSeconds,
    );
  }

  factory WorkoutTimerConfiguration.forTime({required int totalSeconds}) {
    return WorkoutTimerConfiguration(
      type: WorkoutTimerType.forTime,
      workSeconds: totalSeconds,
    );
  }

  factory WorkoutTimerConfiguration.emom({
    required int intervalSeconds,
    required int rounds,
  }) {
    return WorkoutTimerConfiguration(
      type: WorkoutTimerType.emom,
      workSeconds: intervalSeconds,
      rounds: rounds,
    );
  }

  factory WorkoutTimerConfiguration.tabata({
    required int workSeconds,
    required int restSeconds,
    required int rounds,
  }) {
    return WorkoutTimerConfiguration(
      type: WorkoutTimerType.tabata,
      workSeconds: workSeconds,
      restSeconds: restSeconds,
      rounds: rounds,
    );
  }

  /// Parses [toJson] output. Returns null for unknown or invalid data.
  static WorkoutTimerConfiguration? fromJson(Map<String, Object?>? json) {
    if (json == null) return null;
    final type = WorkoutTimerType.values
        .where((value) => value.name == json['type'])
        .firstOrNull;
    final work = (json['workSeconds'] as num?)?.toInt();
    if (type == null || work == null || work <= 0) return null;
    return WorkoutTimerConfiguration(
      type: type,
      workSeconds: work,
      restSeconds: (json['restSeconds'] as num?)?.toInt() ?? 0,
      rounds: (json['rounds'] as num?)?.toInt() ?? 0,
    );
  }

  final WorkoutTimerType type;
  final int workSeconds;
  final int restSeconds;
  final int rounds;

  int get primaryWorkSeconds => math.max(workSeconds, 0);
  int get roundCount => math.max(rounds, 0);
  int get restIntervalSeconds =>
      type == WorkoutTimerType.tabata ? math.max(restSeconds, 0) : 0;
  bool get hasRounds =>
      roundCount > 0 &&
      (type == WorkoutTimerType.emom || type == WorkoutTimerType.tabata);
  bool get hasRest => hasRounds && restIntervalSeconds > 0;

  /// True when the timer counts up towards a cap instead of down.
  bool get countsUp => type == WorkoutTimerType.forTime;

  int get totalWorkoutSeconds {
    if (!hasRounds) return primaryWorkSeconds;
    final cycle = primaryWorkSeconds + restIntervalSeconds;
    return math.max(roundCount * cycle - restIntervalSeconds, 0);
  }

  Map<String, Object?> toJson() => {
    'type': type.name,
    'workSeconds': workSeconds,
    'restSeconds': restSeconds,
    'rounds': rounds,
  };

  @override
  bool operator ==(Object other) =>
      other is WorkoutTimerConfiguration &&
      other.type == type &&
      other.workSeconds == workSeconds &&
      other.restIntervalSeconds == restIntervalSeconds &&
      other.roundCount == roundCount;

  @override
  int get hashCode =>
      Object.hash(type, workSeconds, restIntervalSeconds, roundCount);
}

class WorkoutTimerSnapshot {
  const WorkoutTimerSnapshot({
    required this.phase,
    required this.currentRound,
    required this.phaseDuration,
    required this.phaseRemaining,
    required this.overallElapsed,
    required this.totalWorkoutSeconds,
  });

  final WorkoutTimerPhase phase;
  final int currentRound;
  final int phaseDuration;
  final int phaseRemaining;
  final int overallElapsed;
  final int totalWorkoutSeconds;

  bool get isComplete => phase == WorkoutTimerPhase.complete;

  int get totalRemaining =>
      (totalWorkoutSeconds - overallElapsed).clamp(0, totalWorkoutSeconds);

  double get phaseProgress =>
      phaseDuration == 0 ? 0 : 1 - (phaseRemaining / phaseDuration);

  double get totalProgress => totalWorkoutSeconds == 0
      ? 0
      : (overallElapsed / totalWorkoutSeconds).clamp(0, 1).toDouble();
}

/// Pure timer maths: the state at any elapsed second is computed directly,
/// so callers can derive it from a monotonic clock without drift.
class WorkoutTimerEngine {
  const WorkoutTimerEngine(this.configuration);

  final WorkoutTimerConfiguration configuration;

  WorkoutTimerSnapshot initialSnapshot() => snapshotAt(0);

  /// Advances [snapshot] by one second.
  WorkoutTimerSnapshot tick(WorkoutTimerSnapshot snapshot) =>
      snapshotAt(snapshot.overallElapsed + 1);

  WorkoutTimerSnapshot snapshotAt(int elapsedSeconds) {
    final config = configuration;
    final total = config.totalWorkoutSeconds;
    final elapsed = elapsedSeconds.clamp(0, total).toInt();
    final work = config.primaryWorkSeconds;

    if (total <= 0 || elapsed >= total) {
      return WorkoutTimerSnapshot(
        phase: WorkoutTimerPhase.complete,
        currentRound: math.max(config.roundCount, 1),
        phaseDuration: config.hasRounds ? work : total,
        phaseRemaining: 0,
        overallElapsed: elapsed,
        totalWorkoutSeconds: total,
      );
    }

    if (!config.hasRounds) {
      return WorkoutTimerSnapshot(
        phase: WorkoutTimerPhase.work,
        currentRound: 1,
        phaseDuration: work,
        phaseRemaining: work - elapsed,
        overallElapsed: elapsed,
        totalWorkoutSeconds: total,
      );
    }

    final rest = config.restIntervalSeconds;
    final cycle = work + rest;
    final roundIndex = elapsed ~/ cycle;
    final withinCycle = elapsed % cycle;
    final inWork = withinCycle < work;
    return WorkoutTimerSnapshot(
      phase: inWork ? WorkoutTimerPhase.work : WorkoutTimerPhase.rest,
      currentRound: roundIndex + 1,
      phaseDuration: inWork ? work : rest,
      phaseRemaining: inWork ? work - withinCycle : cycle - withinCycle,
      overallElapsed: elapsed,
      totalWorkoutSeconds: total,
    );
  }
}

String formatSeconds(int totalSeconds) {
  final safeSeconds = math.max(totalSeconds, 0);
  final hours = safeSeconds ~/ 3600;
  final minutes = (safeSeconds % 3600) ~/ 60;
  final seconds = safeSeconds % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) return '$hours:$mm:$ss';
  return '$mm:$ss';
}
