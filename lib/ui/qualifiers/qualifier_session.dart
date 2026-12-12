import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../application/workout_session_controller.dart';
import '../../domain/qualifiers.dart';
import '../../domain/workout_models.dart';
import '../../domain/workout_timer.dart';
import '../../l10n/app_localizations.dart';
import '../common/widgets.dart';
import '../workout/workout_labels.dart';
import '../workout/workout_setup_screen.dart';
import 'qualifier_entry_sheet.dart';

/// A draft attempt prefilled from a finished session: the finish time (or
/// capped) for a For Time timer, completed rounds for an AMRAP.
QualifierEntry qualifierFromSession({
  required QualifierEntry template,
  required WorkoutTimerConfiguration? configuration,
  required int elapsedSeconds,
  required int roundsCompleted,
  bool videoSaved = false,
}) {
  final type = template.scoreType;
  final forTime = configuration?.type == WorkoutTimerType.forTime;
  final finished =
      configuration != null &&
      elapsedSeconds > 0 &&
      elapsedSeconds < configuration.totalWorkoutSeconds;
  final amrap = configuration?.type == WorkoutTimerType.amrap;

  return QualifierEntry(
    id: newId(),
    event: template.event,
    workout: template.workout,
    division: template.division,
    scoreType: type,
    performedAt: DateTime.now(),
    timeSeconds: type == QualifierScoreType.time && forTime && finished
        ? elapsedSeconds
        : null,
    rounds: type == QualifierScoreType.roundsReps && amrap
        ? roundsCompleted
        : null,
    reps: type == QualifierScoreType.roundsReps && amrap ? 0 : null,
    videoSaved: videoSaved,
  );
}

/// Opens the attempt sheet for a finished qualifier session and saves the
/// attempt. Returns whether it was saved.
Future<bool> saveQualifierAttempt(
  BuildContext context, {
  required SessionSetup setup,
  required WorkoutSessionController controller,
  bool videoSaved = false,
}) async {
  final template = setup.qualifier!;
  final deps = AppScope.of(context);
  final l10n = AppLocalizations.of(context);
  final known = await deps.qualifiers.all();
  if (!context.mounted) return false;

  final result = await showQualifierEntrySheet(
    context,
    unit: deps.settings.weightUnit,
    knownEvents: {for (final entry in known) entry.event}.toList(),
    initial: qualifierFromSession(
      template: template,
      configuration: setup.configuration,
      elapsedSeconds: controller.elapsedSeconds,
      roundsCompleted: controller.roundsCompleted,
      videoSaved: videoSaved,
    ),
  );
  if (result is! QualifierSaved) return false;
  await deps.qualifiers.save(result.entry);
  if (context.mounted) showMessage(context, l10n.attemptSaved);
  return true;
}

/// The timer a qualifier recording starts with: a For Time cap for timed
/// workouts, otherwise an AMRAP window. Both can be changed on the setup
/// screen.
WorkoutTimerConfiguration defaultQualifierConfiguration(
  QualifierScoreType type,
) => type == QualifierScoreType.time
    ? WorkoutTimerConfiguration.forTime(totalSeconds: 15 * 60)
    : WorkoutTimerConfiguration.amrap(totalSeconds: 12 * 60);

/// Opens the timer setup in qualifier mode, with recording on.
Future<void> openQualifierRecording(
  BuildContext context,
  QualifierEntry template,
) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => WorkoutSetupScreen(
        initialConfiguration: defaultQualifierConfiguration(template.scoreType),
        qualifier: template,
      ),
    ),
  );
}
