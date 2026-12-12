import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../domain/session_timeline.dart';
import '../domain/timer_cues.dart';
import '../domain/workout_timer.dart';

/// Monotonic time source. Wall-clock time would jump with clock changes.
abstract class SessionClock {
  Duration get now;
}

class StopwatchClock implements SessionClock {
  StopwatchClock() : _stopwatch = Stopwatch()..start();

  final Stopwatch _stopwatch;

  @override
  Duration get now => _stopwatch.elapsed;
}

enum SessionStatus { idle, countdown, running, paused, finished }

/// Runs one workout: countdown, timer, pause/resume, finish, score counters
/// and audio cues. All time is derived from [clock], so a delayed or skipped
/// tick never makes the timer drift; it only delays the screen update.
class WorkoutSessionController extends ChangeNotifier {
  WorkoutSessionController({
    required this.configuration,
    required this.countdownSeconds,
    SessionClock? clock,
    this.onCue,
    this.tickInterval = const Duration(milliseconds: 100),
  }) : clock = clock ?? StopwatchClock(),
       _timeline = SessionTimeline(countdownSeconds: countdownSeconds);

  /// Null for a recording without a timer.
  final WorkoutTimerConfiguration? configuration;
  final int countdownSeconds;
  final SessionClock clock;
  final void Function(TimerCue cue)? onCue;

  /// How often the UI is refreshed. Null disables the internal ticker
  /// (tests call [update] directly).
  final Duration? tickInterval;

  SessionTimeline _timeline;
  Duration? _origin;
  Timer? _ticker;
  SessionStatus _status = SessionStatus.idle;
  int _lastCountdownCue = -1;
  int _lastCuedSecond = 0;
  SessionState _state = const SessionState(
    countdownRemaining: 0,
    workoutElapsed: Duration.zero,
    hasStarted: false,
    isPaused: false,
    isFinished: false,
  );

  int roundsCompleted = 0;
  int extraReps = 0;

  SessionStatus get status => _status;
  SessionTimeline get timeline => _timeline;
  SessionState get state => _state;
  bool get isActive =>
      _status == SessionStatus.countdown ||
      _status == SessionStatus.running ||
      _status == SessionStatus.paused;

  /// Time since [start]; for a recording, roughly the video length.
  Duration get sessionDuration =>
      _origin == null ? Duration.zero : clock.now - _origin!;

  int get elapsedSeconds {
    final elapsed = _state.workoutElapsedSeconds;
    final total = configuration?.totalWorkoutSeconds;
    return total == null ? elapsed : math.min(elapsed, total);
  }

  WorkoutTimerSnapshot? get snapshot {
    final config = configuration;
    if (config == null) return null;
    return WorkoutTimerEngine(config).snapshotAt(elapsedSeconds);
  }

  /// The big number on screen: time left in the phase, or time elapsed for
  /// For Time.
  int get displaySeconds {
    final config = configuration;
    final current = snapshot;
    if (config == null || current == null) return elapsedSeconds;
    return config.countsUp ? elapsedSeconds : current.phaseRemaining;
  }

  void start() {
    if (_status != SessionStatus.idle) return;
    _origin = clock.now;
    if (countdownSeconds > 0) {
      _timeline.add(SessionEventType.countdownStarted, Duration.zero);
      _status = SessionStatus.countdown;
    } else {
      _timeline.add(SessionEventType.started, Duration.zero);
      _status = SessionStatus.running;
      _cue(TimerCue.go);
    }
    final interval = tickInterval;
    if (interval != null) {
      _ticker = Timer.periodic(interval, (_) => update());
    }
    update();
  }

  /// Recomputes the state from the clock and plays due cues.
  void update() {
    final origin = _origin;
    if (origin == null) return;
    final t = clock.now - origin;

    if (_status == SessionStatus.countdown &&
        t >= Duration(seconds: countdownSeconds)) {
      _timeline.add(
        SessionEventType.started,
        Duration(seconds: countdownSeconds),
      );
      _status = SessionStatus.running;
      _cue(TimerCue.go);
    }

    _state = _timeline.stateAt(t);

    if (_state.isCountingDown &&
        _state.countdownRemaining != _lastCountdownCue) {
      _lastCountdownCue = _state.countdownRemaining;
      _cue(TimerCue.countdownTick);
    }

    final config = configuration;
    if (config != null && _status == SessionStatus.running) {
      final second = _state.workoutElapsedSeconds;
      if (second > _lastCuedSecond) {
        // After a long stall (app in background) only the latest cues play.
        for (final cue in cuesAtSecond(config, second)) {
          _cue(cue);
        }
        _lastCuedSecond = second;
      }
      if (second >= config.totalWorkoutSeconds) {
        _finishAt(t);
        return;
      }
    }
    notifyListeners();
  }

  void pause() {
    if (_status != SessionStatus.running) return;
    _timeline.add(SessionEventType.paused, sessionDuration);
    _status = SessionStatus.paused;
    update();
  }

  void resume() {
    if (_status != SessionStatus.paused) return;
    _timeline.add(SessionEventType.resumed, sessionDuration);
    _status = SessionStatus.running;
    update();
  }

  /// Stops the workout now (For Time finish, or the user ends early).
  void finish() {
    if (_status == SessionStatus.idle || _status == SessionStatus.finished) {
      return;
    }
    if (_status == SessionStatus.countdown) {
      // Never started: record a zero-length workout.
      _timeline.add(SessionEventType.started, sessionDuration);
      _status = SessionStatus.running;
    }
    _finishAt(sessionDuration);
  }

  void _finishAt(Duration t) {
    _timeline.add(SessionEventType.finished, t);
    _status = SessionStatus.finished;
    _ticker?.cancel();
    _ticker = null;
    _state = _timeline.stateAt(t);
    notifyListeners();
  }

  void reset() {
    _ticker?.cancel();
    _ticker = null;
    _timeline = SessionTimeline(countdownSeconds: countdownSeconds);
    _origin = null;
    _status = SessionStatus.idle;
    _lastCountdownCue = -1;
    _lastCuedSecond = 0;
    roundsCompleted = 0;
    extraReps = 0;
    _state = const SessionState(
      countdownRemaining: 0,
      workoutElapsed: Duration.zero,
      hasStarted: false,
      isPaused: false,
      isFinished: false,
    );
    notifyListeners();
  }

  void addRound() {
    roundsCompleted++;
    notifyListeners();
  }

  void removeRound() {
    if (roundsCompleted == 0) return;
    roundsCompleted--;
    notifyListeners();
  }

  void _cue(TimerCue cue) => onCue?.call(cue);

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
