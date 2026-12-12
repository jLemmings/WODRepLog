import 'dart:math' as math;

/// A logged lift. Weights are always stored in kilograms.
class LiftEntry {
  const LiftEntry({
    required this.id,
    required this.liftName,
    required this.weight,
    required this.reps,
    required this.performedAt,
    this.notes = '',
  });

  final String id;
  final String liftName;

  /// Kilograms.
  final double weight;
  final int reps;
  final DateTime performedAt;
  final String notes;

  /// Epley estimate; a single rep is the 1RM itself.
  double get estimatedOneRepMax =>
      reps <= 1 ? weight : weight * (1 + reps / 30);

  LiftEntry copyWith({
    String? liftName,
    double? weight,
    int? reps,
    DateTime? performedAt,
    String? notes,
  }) {
    return LiftEntry(
      id: id,
      liftName: liftName ?? this.liftName,
      weight: weight ?? this.weight,
      reps: reps ?? this.reps,
      performedAt: performedAt ?? this.performedAt,
      notes: notes ?? this.notes,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'liftName': liftName,
    'weight': weight,
    'reps': reps,
    'performedAt': performedAt.toIso8601String(),
  };

  factory LiftEntry.fromJson(Map<String, Object?> json) {
    return LiftEntry(
      id: (json['id'] as String?) ?? '',
      liftName: (json['liftName'] as String?) ?? '',
      weight: (json['weight'] as num?)?.toDouble() ?? 0,
      reps: (json['reps'] as num?)?.toInt() ?? 1,
      performedAt:
          DateTime.tryParse((json['performedAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toRow() => {
    'id': id,
    'lift_name': liftName,
    'weight_kg': weight,
    'reps': reps,
    'performed_at': performedAt.toIso8601String(),
    'notes': notes,
  };

  static LiftEntry? fromRow(Map<String, Object?> row) {
    final performedAt = DateTime.tryParse('${row['performed_at']}');
    final name = (row['lift_name'] as String?)?.trim() ?? '';
    if (performedAt == null || name.isEmpty) return null;
    return LiftEntry(
      id: '${row['id']}',
      liftName: name,
      weight: (row['weight_kg'] as num?)?.toDouble() ?? 0,
      reps: (row['reps'] as num?)?.toInt() ?? 1,
      performedAt: performedAt,
      notes: (row['notes'] as String?) ?? '',
    );
  }
}

class LiftStats {
  const LiftStats({required this.entries});

  final List<LiftEntry> entries;

  List<String> get liftNames {
    final names = entries
        .map((entry) => entry.liftName.trim())
        .where((name) => name.isNotEmpty);
    return names.toSet().toList()..sort();
  }

  List<LiftEntry> entriesFor(String liftName, {DateTime? since}) {
    final normalized = _normalize(liftName);
    return entries
        .where((entry) => _normalize(entry.liftName) == normalized)
        .where((entry) => since == null || !entry.performedAt.isBefore(since))
        .toList()
      ..sort((a, b) => a.performedAt.compareTo(b.performedAt));
  }

  LiftEntry? bestEntryFor(String liftName) {
    final liftEntries = entriesFor(liftName);
    if (liftEntries.isEmpty) return null;
    return liftEntries.reduce(
      (best, entry) =>
          entry.estimatedOneRepMax > best.estimatedOneRepMax ? entry : best,
    );
  }

  bool isNewPr(LiftEntry entry) {
    final previousBest = entries
        .where(
          (candidate) =>
              _normalize(candidate.liftName) == _normalize(entry.liftName) &&
              candidate.performedAt.isBefore(entry.performedAt),
        )
        .fold<double>(0, (best, candidate) {
          return math.max(best, candidate.estimatedOneRepMax);
        });
    return entry.estimatedOneRepMax > previousBest;
  }

  static String _normalize(String name) => name.trim().toLowerCase();
}
