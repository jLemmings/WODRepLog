/// Qualification workouts (Open, online qualifiers, …): one entry per attempt.
library;

enum QualifierDivision {
  rx,
  scaled,
  foundations;

  static QualifierDivision parse(Object? value) => QualifierDivision.values
      .firstWhere((d) => d.name == value, orElse: () => QualifierDivision.rx);
}

/// How a workout is scored.
enum QualifierScoreType {
  /// For time; when capped, the reps done at the cap.
  time,

  /// Total reps.
  reps,

  /// Rounds plus extra reps.
  roundsReps,

  /// Heaviest load.
  load;

  static QualifierScoreType? tryParse(Object? value) {
    for (final type in values) {
      if (type.name == value) return type;
    }
    return null;
  }
}

class QualifierEntry {
  const QualifierEntry({
    required this.id,
    required this.event,
    required this.workout,
    required this.division,
    required this.scoreType,
    required this.performedAt,
    this.timeSeconds,
    this.rounds,
    this.reps,
    this.loadKg,
    this.tiebreakSeconds,
    this.submitted = false,
    this.videoSaved = false,
    this.notes = '',
  });

  final String id;

  /// e.g. "Open 2026".
  final String event;

  /// e.g. "26.1".
  final String workout;
  final QualifierDivision division;
  final QualifierScoreType scoreType;
  final DateTime performedAt;

  /// [QualifierScoreType.time]: the finishing time, or null when capped.
  final int? timeSeconds;
  final int? rounds;

  /// Reps for [QualifierScoreType.reps], extra reps for
  /// [QualifierScoreType.roundsReps], reps at the cap for a capped time.
  final int? reps;
  final double? loadKg;
  final int? tiebreakSeconds;

  /// Whether this attempt was submitted to the leaderboard.
  final bool submitted;

  /// Whether a proof video with the overlay was saved for this attempt.
  final bool videoSaved;
  final String notes;

  bool get isCapped =>
      scoreType == QualifierScoreType.time && timeSeconds == null;

  /// Attempts at the same workout in the same division are compared.
  String get groupKey =>
      '${event.trim().toLowerCase()}|${workout.trim().toLowerCase()}|${division.name}';

  QualifierEntry copyWith({bool? submitted}) => QualifierEntry(
    id: id,
    event: event,
    workout: workout,
    division: division,
    scoreType: scoreType,
    performedAt: performedAt,
    timeSeconds: timeSeconds,
    rounds: rounds,
    reps: reps,
    loadKg: loadKg,
    tiebreakSeconds: tiebreakSeconds,
    submitted: submitted ?? this.submitted,
    videoSaved: videoSaved,
    notes: notes,
  );

  /// The same event, workout, division and scoring, without a score: the
  /// starting point for another attempt.
  QualifierEntry asTemplate() => QualifierEntry(
    id: '',
    event: event,
    workout: workout,
    division: division,
    scoreType: scoreType,
    performedAt: DateTime.now(),
  );

  Map<String, Object?> toRow() => {
    'id': id,
    'event': event,
    'workout': workout,
    'division': division.name,
    'score_type': scoreType.name,
    'time_seconds': timeSeconds,
    'rounds': rounds,
    'reps': reps,
    'load_kg': loadKg,
    'tiebreak_seconds': tiebreakSeconds,
    'performed_at': performedAt.toIso8601String(),
    'submitted': submitted ? 1 : 0,
    'video_saved': videoSaved ? 1 : 0,
    'notes': notes,
  };

  /// Returns null for rows that are missing required fields.
  static QualifierEntry? fromRow(Map<String, Object?> row) {
    final id = row['id'];
    final event = row['event'];
    final workout = row['workout'];
    final scoreType = QualifierScoreType.tryParse(row['score_type']);
    final performedAt = DateTime.tryParse('${row['performed_at']}');
    if (id is! String ||
        id.isEmpty ||
        event is! String ||
        event.trim().isEmpty ||
        workout is! String ||
        workout.trim().isEmpty ||
        scoreType == null ||
        performedAt == null) {
      return null;
    }
    final entry = QualifierEntry(
      id: id,
      event: event.trim(),
      workout: workout.trim(),
      division: QualifierDivision.parse(row['division']),
      scoreType: scoreType,
      performedAt: performedAt,
      timeSeconds: _int(row['time_seconds']),
      rounds: _int(row['rounds']),
      reps: _int(row['reps']),
      loadKg: (row['load_kg'] as num?)?.toDouble(),
      tiebreakSeconds: _int(row['tiebreak_seconds']),
      submitted: row['submitted'] == 1 || row['submitted'] == true,
      videoSaved: row['video_saved'] == 1 || row['video_saved'] == true,
      notes: (row['notes'] as String?) ?? '',
    );
    return entry.hasScore ? entry : null;
  }

  /// Whether the fields needed for [scoreType] are filled in.
  bool get hasScore => switch (scoreType) {
    QualifierScoreType.time => timeSeconds != null || reps != null,
    QualifierScoreType.reps => reps != null,
    QualifierScoreType.roundsReps => rounds != null,
    QualifierScoreType.load => loadKg != null && loadKg! > 0,
  };
}

int? _int(Object? value) => (value as num?)?.toInt();

/// Negative when [a] is the better attempt. Only meaningful for entries with
/// the same [QualifierEntry.scoreType]. A lower tiebreak wins a tie.
int compareQualifierScores(QualifierEntry a, QualifierEntry b) {
  int higherWins(num? x, num? y) => (y ?? -1).compareTo(x ?? -1);

  var result = switch (a.scoreType) {
    QualifierScoreType.time => switch ((a.timeSeconds, b.timeSeconds)) {
      (final int x, final int y) => x.compareTo(y),
      (int(), null) => -1,
      (null, int()) => 1,
      (null, null) => higherWins(a.reps, b.reps),
    },
    QualifierScoreType.reps => higherWins(a.reps, b.reps),
    QualifierScoreType.roundsReps => () {
      final rounds = higherWins(a.rounds, b.rounds);
      return rounds != 0 ? rounds : higherWins(a.reps ?? 0, b.reps ?? 0);
    }(),
    QualifierScoreType.load => higherWins(a.loadKg, b.loadKg),
  };
  if (result == 0) {
    final x = a.tiebreakSeconds, y = b.tiebreakSeconds;
    if (x != null && y != null) {
      result = x.compareTo(y);
    } else if (x != null) {
      result = -1;
    } else if (y != null) {
      result = 1;
    }
  }
  return result;
}

/// The ids of the best attempt for each workout and division, counted only
/// where there is more than one attempt to choose from.
Set<String> bestQualifierAttempts(Iterable<QualifierEntry> entries) {
  final groups = <String, List<QualifierEntry>>{};
  for (final entry in entries) {
    groups.putIfAbsent(entry.groupKey, () => []).add(entry);
  }
  return {
    for (final group in groups.values)
      if (group.length > 1 &&
          group.every((e) => e.scoreType == group.first.scoreType))
        (group.toList()..sort(compareQualifierScores)).first.id,
  };
}

/// Parses "m:ss", "h:mm:ss" or plain seconds. Returns null when invalid.
int? parseDuration(String input) {
  final text = input.trim();
  if (text.isEmpty) return null;
  final parts = text.split(':');
  if (parts.length > 3) return null;
  var total = 0;
  for (final (index, part) in parts.indexed) {
    final value = int.tryParse(part);
    if (value == null || value < 0) return null;
    // Every part after the first is a 0–59 component.
    if (index > 0 && (value > 59 || part.length != 2)) return null;
    total = total * 60 + value;
  }
  return total;
}
