import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/application/workout_session_controller.dart';
import 'package:wodreplog/domain/session_timeline.dart';
import 'package:wodreplog/domain/timer_cues.dart';
import 'package:wodreplog/domain/workout_timer.dart';

class FakeClock implements SessionClock {
  @override
  Duration now = Duration.zero;

  void advance(Duration by) => now += by;
}

void main() {
  late FakeClock clock;
  late List<TimerCue> cues;

  WorkoutSessionController create(
    WorkoutTimerConfiguration config, {
    int countdown = 3,
  }) => WorkoutSessionController(
    configuration: config,
    countdownSeconds: countdown,
    clock: clock,
    onCue: cues.add,
    tickInterval: null,
  );

  void step(WorkoutSessionController session, Duration by) {
    clock.advance(by);
    session.update();
  }

  setUp(() {
    clock = FakeClock();
    cues = [];
  });

  test('countdown ticks, then starts exactly on time', () {
    final session = create(WorkoutTimerConfiguration.amrap(totalSeconds: 60));
    session.start();
    expect(session.status, SessionStatus.countdown);
    expect(session.state.countdownRemaining, 3);

    step(session, const Duration(seconds: 1));
    step(session, const Duration(seconds: 1));
    // The UI ticker is late: the start event is still at exactly 3 s.
    step(session, const Duration(milliseconds: 1400));

    expect(session.status, SessionStatus.running);
    expect(cues, [
      TimerCue.countdownTick,
      TimerCue.countdownTick,
      TimerCue.countdownTick,
      TimerCue.go,
    ]);
    expect(
      session.timeline.offsetOf(SessionEventType.started),
      const Duration(seconds: 3),
    );
    expect(session.state.workoutElapsed, const Duration(milliseconds: 400));
  });

  test('timing comes from the clock, not from tick counts', () {
    final session = create(
      WorkoutTimerConfiguration.amrap(totalSeconds: 600),
      countdown: 0,
    )..start();
    // Only two updates over 42.5 seconds.
    step(session, const Duration(seconds: 20));
    step(session, const Duration(milliseconds: 22500));
    expect(session.elapsedSeconds, 42);
    expect(session.displaySeconds, 558);
  });

  test('pause excludes time from the workout', () {
    final session = create(
      WorkoutTimerConfiguration.forTime(totalSeconds: 600),
      countdown: 0,
    )..start();
    step(session, const Duration(seconds: 10));
    session.pause();
    expect(session.status, SessionStatus.paused);
    step(session, const Duration(seconds: 30));
    expect(session.elapsedSeconds, 10);
    session.resume();
    step(session, const Duration(seconds: 5));
    expect(session.elapsedSeconds, 15);
    expect(session.displaySeconds, 15);
  });

  test('finishes automatically at the end and plays the finish cue', () {
    final session = create(
      WorkoutTimerConfiguration.emom(intervalSeconds: 10, rounds: 2),
      countdown: 0,
    )..start();
    for (var i = 0; i < 25; i++) {
      step(session, const Duration(seconds: 1));
    }
    expect(session.status, SessionStatus.finished);
    expect(session.elapsedSeconds, 20);
    expect(cues.where((cue) => cue == TimerCue.workStart), hasLength(1));
    expect(cues.last, TimerCue.finish);
  });

  test('For Time finish records the finish time and round counter works', () {
    final session = create(
      WorkoutTimerConfiguration.forTime(totalSeconds: 600),
      countdown: 0,
    )..start();
    step(session, const Duration(seconds: 95));
    session
      ..addRound()
      ..addRound()
      ..removeRound()
      ..finish();
    expect(session.status, SessionStatus.finished);
    expect(session.state.isFinished, isTrue);
    expect(session.elapsedSeconds, 95);
    expect(session.roundsCompleted, 1);

    step(session, const Duration(seconds: 10));
    expect(session.elapsedSeconds, 95);
  });

  test('reset returns to idle', () {
    final session = create(WorkoutTimerConfiguration.amrap(totalSeconds: 60))
      ..start();
    step(session, const Duration(seconds: 5));
    session.reset();
    expect(session.status, SessionStatus.idle);
    expect(session.timeline.isEmpty, isTrue);
    expect(session.elapsedSeconds, 0);
  });
}
