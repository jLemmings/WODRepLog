import '../../domain/qualifiers.dart';
import '../../domain/strength_tools.dart';
import '../../domain/workout_timer.dart';
import '../../l10n/app_localizations.dart';

String divisionLabel(AppLocalizations l10n, QualifierDivision division) =>
    switch (division) {
      QualifierDivision.rx => l10n.divisionRx,
      QualifierDivision.scaled => l10n.divisionScaled,
      QualifierDivision.foundations => l10n.divisionFoundations,
    };

String scoreTypeLabel(AppLocalizations l10n, QualifierScoreType type) =>
    switch (type) {
      QualifierScoreType.time => l10n.scoreTime,
      QualifierScoreType.reps => l10n.scoreReps,
      QualifierScoreType.roundsReps => l10n.scoreRoundsReps,
      QualifierScoreType.load => l10n.scoreLoad,
    };

/// The score as shown in lists, e.g. "8:42", "CAP + 12", "5 + 14", "102.5 kg".
String qualifierScore(
  AppLocalizations l10n,
  QualifierEntry entry,
  WeightUnit unit,
) {
  return switch (entry.scoreType) {
    QualifierScoreType.time => switch (entry.timeSeconds) {
      final int seconds => formatSeconds(seconds),
      null => l10n.cappedScore(entry.reps ?? 0),
    },
    QualifierScoreType.reps => l10n.repsCount(entry.reps ?? 0),
    QualifierScoreType.roundsReps =>
      '${entry.rounds ?? 0} + ${entry.reps ?? 0}',
    QualifierScoreType.load =>
      '${formatWeight(unit.fromKg(entry.loadKg ?? 0))} ${unit.symbol}',
  };
}
