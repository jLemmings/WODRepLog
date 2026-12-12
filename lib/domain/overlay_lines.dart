import 'session_timeline.dart';
import 'workout_timer.dart';

class OverlayLine {
  const OverlayLine(this.label, this.value);

  final String label;
  final String value;

  Map<String, String> toJson() => {'label': label, 'value': value};

  @override
  bool operator ==(Object other) =>
      other is OverlayLine && other.label == label && other.value == value;

  @override
  int get hashCode => Object.hash(label, value);
}

/// Localized text used in overlays. Built once from AppLocalizations so the
/// domain code and the native video renderers never hardcode language.
class OverlayLabels {
  const OverlayLabels({
    required this.countdown,
    required this.startsIn,
    required this.remaining,
    required this.round,
    required this.emom,
    required this.amrap,
    required this.forTime,
    required this.tabata,
    required this.nextStart,
    required this.elapsed,
    required this.work,
    required this.rest,
    required this.status,
    required this.paused,
    required this.complete,
    required this.finalTime,
    required this.remainingSuffix,
    required this.elapsedSuffix,
    required this.athlete,
    required this.event,
    required this.workout,
  });

  final String countdown;
  final String startsIn;
  final String remaining;
  final String round;
  final String emom;
  final String amrap;
  final String forTime;
  final String tabata;
  final String nextStart;
  final String elapsed;
  final String work;
  final String rest;
  final String status;
  final String paused;
  final String complete;
  final String finalTime;
  final String remainingSuffix;
  final String elapsedSuffix;
  final String athlete;
  final String event;
  final String workout;

  String titleFor(WorkoutTimerType type) => switch (type) {
    WorkoutTimerType.emom => emom,
    WorkoutTimerType.amrap => amrap,
    WorkoutTimerType.forTime => forTime,
    WorkoutTimerType.tabata => tabata,
  };
}

List<OverlayLine> buildMetadataOverlayLines({
  required String athleteName,
  required String eventName,
  required String workoutTitle,
  required OverlayLabels labels,
}) {
  return [
    if (athleteName.trim().isNotEmpty)
      OverlayLine(labels.athlete, athleteName.trim()),
    if (eventName.trim().isNotEmpty)
      OverlayLine(labels.event, eventName.trim()),
    if (workoutTitle.trim().isNotEmpty)
      OverlayLine(labels.workout, workoutTitle.trim()),
  ];
}

/// The timer panel lines for [state].
List<OverlayLine> buildTimerOverlayLines({
  required WorkoutTimerConfiguration? configuration,
  required SessionState state,
  required OverlayLabels labels,
}) {
  if (state.isCountingDown) {
    return [
      OverlayLine(labels.countdown, labels.startsIn),
      OverlayLine(labels.remaining, '${state.countdownRemaining}s'),
    ];
  }

  final config = configuration;
  if (config == null || !state.hasStarted) return const [];

  final engine = WorkoutTimerEngine(config);
  final elapsed = state.workoutElapsedSeconds;
  final snapshot = engine.snapshotAt(elapsed);
  final title = labels.titleFor(config.type);
  final done = state.isFinished || snapshot.isComplete;

  final lines = <OverlayLine>[];
  switch (config.type) {
    case WorkoutTimerType.emom:
      final rounds = config.roundCount;
      lines
        ..add(
          OverlayLine(
            title,
            done
                ? labels.complete
                : '${labels.round} ${snapshot.currentRound}/$rounds',
          ),
        )
        ..addAll([
          if (!done)
            OverlayLine(
              labels.nextStart,
              formatSeconds(snapshot.phaseRemaining),
            ),
          OverlayLine(labels.elapsed, formatSeconds(elapsed)),
        ]);
    case WorkoutTimerType.amrap:
      lines.addAll([
        OverlayLine(
          title,
          done
              ? labels.complete
              : '${formatSeconds(snapshot.totalRemaining)} '
                    '${labels.remainingSuffix}',
        ),
        OverlayLine(labels.elapsed, formatSeconds(elapsed)),
      ]);
    case WorkoutTimerType.forTime:
      if (done) {
        lines.addAll([
          OverlayLine(title, labels.complete),
          OverlayLine(labels.finalTime, formatSeconds(elapsed)),
        ]);
      } else {
        lines.addAll([
          OverlayLine(
            title,
            '${formatSeconds(elapsed)} ${labels.elapsedSuffix}',
          ),
          OverlayLine(labels.remaining, formatSeconds(snapshot.totalRemaining)),
        ]);
      }
    case WorkoutTimerType.tabata:
      lines.add(
        OverlayLine(
          title,
          done
              ? labels.complete
              : '${labels.round} ${snapshot.currentRound}/${config.roundCount}',
        ),
      );
      if (!done) {
        lines.add(
          OverlayLine(
            snapshot.phase == WorkoutTimerPhase.rest
                ? labels.rest
                : labels.work,
            formatSeconds(snapshot.phaseRemaining),
          ),
        );
      }
      lines.add(OverlayLine(labels.elapsed, formatSeconds(elapsed)));
  }

  if (state.isPaused && !done) {
    lines.add(OverlayLine(labels.status, labels.paused));
  }
  return lines;
}

/// One list of timer lines per second of video, for the native renderers.
List<List<OverlayLine>> buildOverlayFrames({
  required SessionTimeline timeline,
  required WorkoutTimerConfiguration? configuration,
  required OverlayLabels labels,
  required Duration videoDuration,
}) {
  final seconds = (videoDuration.inMilliseconds / 1000).ceil() + 1;
  return [
    for (var second = 0; second < seconds; second++)
      buildTimerOverlayLines(
        configuration: configuration,
        state: timeline.stateAt(Duration(seconds: second)),
        labels: labels,
      ),
  ];
}
