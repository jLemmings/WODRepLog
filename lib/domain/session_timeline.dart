import 'dart:math' as math;

enum SessionEventType { countdownStarted, started, paused, resumed, finished }

/// Something that happened during a session, [offset] after the session
/// origin (for recordings: the moment the camera started recording).
class SessionEvent {
  const SessionEvent(this.type, this.offset);

  final SessionEventType type;
  final Duration offset;
}

/// The session state at one point in time.
class SessionState {
  const SessionState({
    required this.countdownRemaining,
    required this.workoutElapsed,
    required this.hasStarted,
    required this.isPaused,
    required this.isFinished,
  });

  /// Whole seconds left in the countdown (shown as 3, 2, 1); 0 once started.
  final int countdownRemaining;

  /// Time spent running (pauses excluded).
  final Duration workoutElapsed;
  final bool hasStarted;
  final bool isPaused;
  final bool isFinished;

  bool get isCountingDown => countdownRemaining > 0 && !hasStarted;
  int get workoutElapsedSeconds => workoutElapsed.inSeconds;
}

/// An append-only list of [SessionEvent]s that can answer "what did the
/// timer show at offset t?" for any t. Used for the live UI and to render
/// the overlay burned into the video, so both always agree.
class SessionTimeline {
  SessionTimeline({required this.countdownSeconds});

  final int countdownSeconds;
  final List<SessionEvent> _events = [];

  List<SessionEvent> get events => List.unmodifiable(_events);
  bool get isEmpty => _events.isEmpty;

  void add(SessionEventType type, Duration offset) {
    if (_events.isNotEmpty && offset < _events.last.offset) {
      offset = _events.last.offset;
    }
    _events.add(SessionEvent(type, offset));
  }

  Duration? offsetOf(SessionEventType type) {
    for (final event in _events) {
      if (event.type == type) return event.offset;
    }
    return null;
  }

  SessionState stateAt(Duration t) {
    Duration? countdownStart;
    Duration? runningSince;
    var accumulated = Duration.zero;
    var started = false;
    var paused = false;
    var finished = false;

    for (final event in _events) {
      if (event.offset > t) break;
      switch (event.type) {
        case SessionEventType.countdownStarted:
          countdownStart = event.offset;
        case SessionEventType.started:
          started = true;
          runningSince = event.offset;
        case SessionEventType.paused:
          if (runningSince != null) {
            accumulated += event.offset - runningSince;
            runningSince = null;
          }
          paused = true;
        case SessionEventType.resumed:
          runningSince ??= event.offset;
          paused = false;
        case SessionEventType.finished:
          if (runningSince != null) {
            accumulated += event.offset - runningSince;
            runningSince = null;
          }
          finished = true;
          paused = false;
      }
    }

    if (runningSince != null) accumulated += t - runningSince;

    var countdownRemaining = 0;
    if (!started && countdownStart != null) {
      final elapsedMs = (t - countdownStart).inMilliseconds;
      countdownRemaining = math.max(countdownSeconds - (elapsedMs ~/ 1000), 0);
    }

    return SessionState(
      countdownRemaining: countdownRemaining,
      workoutElapsed: accumulated,
      hasStarted: started,
      isPaused: paused,
      isFinished: finished,
    );
  }
}
