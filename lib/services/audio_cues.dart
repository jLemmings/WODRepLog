import 'dart:async';

import 'package:flutter/services.dart';

import '../domain/timer_cues.dart';

/// Plays a sine beep through the platform channel.
class NativeBeepService {
  const NativeBeepService({
    this.channel = const MethodChannel('ch.joshuahemmings.wodreplog/beep'),
  });

  final MethodChannel channel;

  Future<void> play(Duration duration) async {
    try {
      await channel.invokeMethod<void>('playBeep', {
        'durationMs': duration.inMilliseconds,
      });
    } on MissingPluginException {
      // Audio cues are non-critical.
    } on PlatformException {
      // Audio cues are non-critical.
    }
  }

  Future<void> stop() async {
    try {
      await channel.invokeMethod<void>('stopBeep');
    } on MissingPluginException {
      // Audio cues are non-critical.
    } on PlatformException {
      // Audio cues are non-critical.
    }
  }
}

/// Turns [TimerCue]s into beeps and haptic feedback.
class CuePlayer {
  const CuePlayer(this._beeps);

  final NativeBeepService _beeps;

  static const _short = Duration(milliseconds: 180);
  static const _medium = Duration(milliseconds: 600);
  static const _long = Duration(milliseconds: 1500);

  Future<void> play(TimerCue cue) async {
    switch (cue) {
      case TimerCue.countdownTick:
      case TimerCue.phaseWarning:
        unawaited(HapticFeedback.selectionClick());
        await _beeps.play(_short);
      case TimerCue.go:
      case TimerCue.workStart:
        unawaited(HapticFeedback.heavyImpact());
        await _beeps.play(_long);
      case TimerCue.restStart:
        unawaited(HapticFeedback.mediumImpact());
        await _beeps.play(_medium);
      case TimerCue.halfway:
        unawaited(HapticFeedback.mediumImpact());
        await _beeps.play(_short);
        await Future<void>.delayed(const Duration(milliseconds: 280));
        await _beeps.play(_short);
      case TimerCue.finish:
        unawaited(HapticFeedback.heavyImpact());
        await _beeps.play(_long);
    }
  }

  Future<void> stop() => _beeps.stop();
}
