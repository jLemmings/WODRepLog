import 'dart:convert';

import 'workout_timer.dart';

String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

/// A logged workout and its score.
class WorkoutResult {
  const WorkoutResult({
    required this.id,
    required this.name,
    required this.configuration,
    required this.performedAt,
    required this.elapsedSeconds,
    this.finishSeconds,
    this.rounds,
    this.reps,
    this.notes = '',
    this.videoSaved = false,
  });

  final String id;
  final String name;
  final WorkoutTimerConfiguration configuration;
  final DateTime performedAt;

  /// Time the timer ran (pauses excluded).
  final int elapsedSeconds;

  /// For Time: the finishing time, or null when capped.
  final int? finishSeconds;

  /// AMRAP: completed rounds and extra reps.
  final int? rounds;
  final int? reps;
  final String notes;
  final bool videoSaved;

  WorkoutTimerType get type => configuration.type;

  WorkoutResult copyWith({
    String? name,
    int? Function()? finishSeconds,
    int? Function()? rounds,
    int? Function()? reps,
    String? notes,
    bool? videoSaved,
  }) {
    return WorkoutResult(
      id: id,
      name: name ?? this.name,
      configuration: configuration,
      performedAt: performedAt,
      elapsedSeconds: elapsedSeconds,
      finishSeconds: finishSeconds != null
          ? finishSeconds()
          : this.finishSeconds,
      rounds: rounds != null ? rounds() : this.rounds,
      reps: reps != null ? reps() : this.reps,
      notes: notes ?? this.notes,
      videoSaved: videoSaved ?? this.videoSaved,
    );
  }

  Map<String, Object?> toRow() => {
    'id': id,
    'name': name,
    'timer_type': configuration.type.name,
    'config_json': jsonEncode(configuration.toJson()),
    'performed_at': performedAt.toIso8601String(),
    'elapsed_seconds': elapsedSeconds,
    'finish_seconds': finishSeconds,
    'rounds': rounds,
    'reps': reps,
    'notes': notes,
    'video_saved': videoSaved ? 1 : 0,
  };

  static WorkoutResult? fromRow(Map<String, Object?> row) {
    final config = _decodeConfig(row['config_json']);
    final performedAt = DateTime.tryParse('${row['performed_at']}');
    if (config == null || performedAt == null) return null;
    return WorkoutResult(
      id: '${row['id']}',
      name: (row['name'] as String?) ?? '',
      configuration: config,
      performedAt: performedAt,
      elapsedSeconds: (row['elapsed_seconds'] as num?)?.toInt() ?? 0,
      finishSeconds: (row['finish_seconds'] as num?)?.toInt(),
      rounds: (row['rounds'] as num?)?.toInt(),
      reps: (row['reps'] as num?)?.toInt(),
      notes: (row['notes'] as String?) ?? '',
      videoSaved: ((row['video_saved'] as num?)?.toInt() ?? 0) == 1,
    );
  }
}

/// True when [result] has the best score among at least two results of the
/// same workout (same name and timer). Only For Time and AMRAP are ranked.
bool isBestResult(WorkoutResult result, List<WorkoutResult> all) {
  final same = all.where(
    (other) =>
        other.name.toLowerCase() == result.name.toLowerCase() &&
        other.configuration == result.configuration,
  );
  if (same.length < 2) return false;
  final own = _rankScore(result);
  if (own == null) return false;
  return same.every((other) {
    final value = _rankScore(other);
    return value == null || value <= own;
  });
}

/// Higher is better; null means unranked (capped or not scored).
int? _rankScore(WorkoutResult result) => switch (result.type) {
  WorkoutTimerType.forTime =>
    result.finishSeconds == null ? null : -result.finishSeconds!,
  WorkoutTimerType.amrap =>
    result.rounds == null ? null : result.rounds! * 10000 + (result.reps ?? 0),
  _ => null,
};

/// A saved or built-in workout that pre-fills the setup screen.
class WorkoutPreset {
  const WorkoutPreset({
    required this.id,
    required this.name,
    required this.configuration,
    this.description = '',
    this.builtIn = false,
  });

  final String id;
  final String name;
  final String description;
  final WorkoutTimerConfiguration configuration;
  final bool builtIn;

  Map<String, Object?> toRow() => {
    'id': id,
    'name': name,
    'description': description,
    'config_json': jsonEncode(configuration.toJson()),
    'created_at': DateTime.now().toIso8601String(),
  };

  static WorkoutPreset? fromRow(Map<String, Object?> row) {
    final config = _decodeConfig(row['config_json']);
    if (config == null) return null;
    return WorkoutPreset(
      id: '${row['id']}',
      name: (row['name'] as String?) ?? '',
      description: (row['description'] as String?) ?? '',
      configuration: config,
    );
  }
}

WorkoutTimerConfiguration? _decodeConfig(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    return WorkoutTimerConfiguration.fromJson(decoded.cast<String, Object?>());
  } on FormatException {
    return null;
  }
}

/// Well-known benchmark workouts. Descriptions are movement standards, which
/// stay in English like the workout names themselves.
const List<WorkoutPreset> benchmarkWorkouts = [
  WorkoutPreset(
    id: 'benchmark-fran',
    name: 'Fran',
    description: '21-15-9 thrusters (43/30 kg) and pull-ups. 10 min cap.',
    configuration: WorkoutTimerConfiguration(
      type: WorkoutTimerType.forTime,
      workSeconds: 600,
    ),
    builtIn: true,
  ),
  WorkoutPreset(
    id: 'benchmark-grace',
    name: 'Grace',
    description: '30 clean and jerks (61/43 kg). 10 min cap.',
    configuration: WorkoutTimerConfiguration(
      type: WorkoutTimerType.forTime,
      workSeconds: 600,
    ),
    builtIn: true,
  ),
  WorkoutPreset(
    id: 'benchmark-cindy',
    name: 'Cindy',
    description: '5 pull-ups, 10 push-ups, 15 air squats.',
    configuration: WorkoutTimerConfiguration(
      type: WorkoutTimerType.amrap,
      workSeconds: 1200,
    ),
    builtIn: true,
  ),
  WorkoutPreset(
    id: 'benchmark-chelsea',
    name: 'Chelsea',
    description: '5 pull-ups, 10 push-ups, 15 air squats every minute.',
    configuration: WorkoutTimerConfiguration(
      type: WorkoutTimerType.emom,
      workSeconds: 60,
      rounds: 30,
    ),
    builtIn: true,
  ),
  WorkoutPreset(
    id: 'benchmark-tabata',
    name: 'Classic Tabata',
    description: '8 rounds of 20 s work and 10 s rest.',
    configuration: WorkoutTimerConfiguration(
      type: WorkoutTimerType.tabata,
      workSeconds: 20,
      restSeconds: 10,
      rounds: 8,
    ),
    builtIn: true,
  ),
];
