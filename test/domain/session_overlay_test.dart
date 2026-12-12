import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/domain/overlay_lines.dart';
import 'package:wodreplog/domain/session_timeline.dart';
import 'package:wodreplog/domain/workout_timer.dart';

import '../support/test_labels.dart';

List<String> values(List<OverlayLine> lines) =>
    lines.map((line) => line.value).toList();

void main() {
  group('SessionTimeline', () {
    test('countdown, run, pause, resume, finish', () {
      final timeline = SessionTimeline(countdownSeconds: 3)
        ..add(SessionEventType.countdownStarted, Duration.zero)
        ..add(SessionEventType.started, const Duration(seconds: 3))
        ..add(SessionEventType.paused, const Duration(seconds: 13))
        ..add(SessionEventType.resumed, const Duration(seconds: 20))
        ..add(SessionEventType.finished, const Duration(seconds: 25));

      final countdown = timeline.stateAt(const Duration(milliseconds: 1500));
      expect(countdown.isCountingDown, isTrue);
      expect(countdown.countdownRemaining, 2);

      expect(
        timeline.stateAt(const Duration(seconds: 8)).workoutElapsedSeconds,
        5,
      );

      final paused = timeline.stateAt(const Duration(seconds: 17));
      expect(paused.isPaused, isTrue);
      expect(paused.workoutElapsedSeconds, 10);

      expect(
        timeline.stateAt(const Duration(seconds: 22)).workoutElapsedSeconds,
        12,
      );

      final done = timeline.stateAt(const Duration(seconds: 40));
      expect(done.isFinished, isTrue);
      expect(done.workoutElapsedSeconds, 15);
      expect(
        timeline.offsetOf(SessionEventType.finished),
        const Duration(seconds: 25),
      );
    });
  });

  group('buildTimerOverlayLines', () {
    SessionState running(
      int seconds, {
      bool paused = false,
      bool finished = false,
    }) => SessionState(
      countdownRemaining: 0,
      workoutElapsed: Duration(seconds: seconds),
      hasStarted: true,
      isPaused: paused,
      isFinished: finished,
    );

    test('countdown', () {
      final lines = buildTimerOverlayLines(
        configuration: WorkoutTimerConfiguration.amrap(totalSeconds: 60),
        state: const SessionState(
          countdownRemaining: 3,
          workoutElapsed: Duration.zero,
          hasStarted: false,
          isPaused: false,
          isFinished: false,
        ),
        labels: testLabels,
      );
      expect(values(lines), ['Starts in', '3s']);
    });

    test('AMRAP', () {
      final lines = buildTimerOverlayLines(
        configuration: WorkoutTimerConfiguration.amrap(totalSeconds: 60),
        state: running(15),
        labels: testLabels,
      );
      expect(lines.first, const OverlayLine('AMRAP', '00:45 remaining'));
      expect(lines.last, const OverlayLine('Elapsed', '00:15'));
    });

    test('EMOM', () {
      final lines = buildTimerOverlayLines(
        configuration: WorkoutTimerConfiguration.emom(
          intervalSeconds: 60,
          rounds: 3,
        ),
        state: running(65),
        labels: testLabels,
      );
      expect(values(lines), ['Round 2/3', '00:55', '01:05']);
    });

    test('For Time finished early shows final time', () {
      final lines = buildTimerOverlayLines(
        configuration: WorkoutTimerConfiguration.forTime(totalSeconds: 600),
        state: running(452, finished: true),
        labels: testLabels,
      );
      expect(lines, const [
        OverlayLine('For Time', 'Complete'),
        OverlayLine('Final time', '07:32'),
      ]);
    });

    test('Tabata shows the phase and paused status', () {
      final lines = buildTimerOverlayLines(
        configuration: WorkoutTimerConfiguration.tabata(
          workSeconds: 20,
          restSeconds: 10,
          rounds: 8,
        ),
        state: running(25, paused: true),
        labels: testLabels,
      );
      expect(lines, const [
        OverlayLine('Tabata', 'Round 1/8'),
        OverlayLine('Rest', '00:05'),
        OverlayLine('Elapsed', '00:25'),
        OverlayLine('Status', 'Paused'),
      ]);
    });

    test('no configuration means no timer panel', () {
      expect(
        buildTimerOverlayLines(
          configuration: null,
          state: running(5),
          labels: testLabels,
        ),
        isEmpty,
      );
    });
  });

  test('metadata lines skip blank values', () {
    final lines = buildMetadataOverlayLines(
      athleteName: ' Sam ',
      eventName: '',
      workoutTitle: 'Fran',
      labels: testLabels,
    );
    expect(lines, const [
      OverlayLine('Athlete', 'Sam'),
      OverlayLine('Workout', 'Fran'),
    ]);
  });

  test('buildOverlayFrames follows the recorded timeline including pauses', () {
    final timeline = SessionTimeline(countdownSeconds: 2)
      ..add(SessionEventType.countdownStarted, Duration.zero)
      ..add(SessionEventType.started, const Duration(seconds: 2))
      ..add(SessionEventType.paused, const Duration(seconds: 4))
      ..add(SessionEventType.resumed, const Duration(seconds: 6));

    final frames = buildOverlayFrames(
      timeline: timeline,
      configuration: WorkoutTimerConfiguration.forTime(totalSeconds: 600),
      labels: testLabels,
      videoDuration: const Duration(milliseconds: 7200),
    );

    expect(frames, hasLength(9));
    expect(values(frames[0]), ['Starts in', '2s']);
    expect(values(frames[1]), ['Starts in', '1s']);
    expect(frames[3].first.value, '00:01 elapsed');
    expect(frames[5].first.value, '00:02 elapsed');
    expect(frames[5].last, const OverlayLine('Status', 'Paused'));
    expect(frames[7].first.value, '00:03 elapsed');
  });
}
