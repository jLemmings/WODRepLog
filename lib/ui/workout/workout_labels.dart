import 'package:material_ui/material_ui.dart';

import '../../domain/overlay_lines.dart';
import '../../domain/qualifiers.dart';
import '../../domain/workout_models.dart';
import '../../domain/workout_timer.dart';
import '../../l10n/app_localizations.dart';

String timerTypeTitle(AppLocalizations l10n, WorkoutTimerType type) =>
    switch (type) {
      WorkoutTimerType.emom => l10n.emomTitle,
      WorkoutTimerType.amrap => l10n.amrapTitle,
      WorkoutTimerType.forTime => l10n.forTimeTitle,
      WorkoutTimerType.tabata => l10n.tabataTitle,
    };

String timerTypeDescription(AppLocalizations l10n, WorkoutTimerType type) =>
    switch (type) {
      WorkoutTimerType.emom => l10n.emomDescription,
      WorkoutTimerType.amrap => l10n.amrapDescription,
      WorkoutTimerType.forTime => l10n.forTimeDescription,
      WorkoutTimerType.tabata => l10n.tabataDescription,
    };

IconData timerTypeIcon(WorkoutTimerType type) => switch (type) {
  WorkoutTimerType.emom => Icons.timer_rounded,
  WorkoutTimerType.amrap => Icons.change_circle_rounded,
  WorkoutTimerType.forTime => Icons.flag_rounded,
  WorkoutTimerType.tabata => Icons.autorenew_rounded,
};

/// One-line summary such as "20:00", "30 × 01:00" or "8 × 00:20 / 00:10".
String describeConfiguration(
  AppLocalizations l10n,
  WorkoutTimerConfiguration config,
) {
  return switch (config.type) {
    WorkoutTimerType.amrap => formatSeconds(config.workSeconds),
    WorkoutTimerType.forTime => l10n.capLabel(
      formatSeconds(config.workSeconds),
    ),
    WorkoutTimerType.emom =>
      '${config.roundCount} × ${formatSeconds(config.workSeconds)}',
    WorkoutTimerType.tabata =>
      '${config.roundCount} × ${formatSeconds(config.workSeconds)} / '
          '${formatSeconds(config.restIntervalSeconds)}',
  };
}

/// The score of a result, e.g. "07:32", "Capped", "5 rounds + 12 reps".
String describeScore(AppLocalizations l10n, WorkoutResult result) {
  switch (result.type) {
    case WorkoutTimerType.forTime:
      final finish = result.finishSeconds;
      return finish == null ? l10n.capped : formatSeconds(finish);
    case WorkoutTimerType.amrap:
      final rounds = result.rounds;
      if (rounds == null) return formatSeconds(result.elapsedSeconds);
      return l10n.roundsAndReps(rounds, result.reps ?? 0);
    case WorkoutTimerType.emom:
    case WorkoutTimerType.tabata:
      return l10n.completedIn(formatSeconds(result.elapsedSeconds));
  }
}

OverlayLabels overlayLabelsOf(AppLocalizations l10n) {
  return OverlayLabels(
    countdown: l10n.countdown,
    startsIn: l10n.startsIn,
    remaining: l10n.remaining,
    round: l10n.round,
    emom: l10n.emomTitle,
    amrap: l10n.amrapTitle,
    forTime: l10n.forTimeTitle,
    tabata: l10n.tabataTitle,
    nextStart: l10n.nextStartLabel,
    elapsed: l10n.elapsed,
    work: l10n.work,
    rest: l10n.rest,
    status: l10n.status,
    paused: l10n.paused,
    complete: l10n.complete,
    finalTime: l10n.finalTime,
    remainingSuffix: l10n.remainingLowercase,
    elapsedSuffix: l10n.elapsedLowercase,
    athlete: l10n.athlete,
    event: l10n.event,
    workout: l10n.workout,
  );
}

/// Everything needed to run one workout.
class SessionSetup {
  const SessionSetup({
    required this.name,
    required this.configuration,
    required this.countdownSeconds,
    this.athleteName = '',
    this.eventName = '',
    this.qualifier,
  });

  final String name;
  final WorkoutTimerConfiguration? configuration;
  final int countdownSeconds;
  final String athleteName;
  final String eventName;

  /// Set when this session is a qualifier attempt: the result is saved as a
  /// [QualifierEntry] built from this template instead of a workout result.
  final QualifierEntry? qualifier;
}
