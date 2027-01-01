import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import 'application/workout_session_controller.dart';
import 'data/repositories.dart';
import 'data/settings_controller.dart';
import 'services/audio_cues.dart';
import 'services/data_transfer_service.dart';
import 'services/platform_services.dart';
import 'services/recording_processor.dart';
import 'services/video_frame_service.dart';
import 'services/video_share_service.dart';

/// Everything screens need, created once in main() (or by tests).
class AppDependencies {
  const AppDependencies({
    required this.settings,
    required this.lifts,
    required this.workouts,
    required this.qualifiers,
    required this.cameras,
    required this.recordingProcessor,
    required this.dataTransfer,
    this.cuePlayer = const CuePlayer(NativeBeepService()),
    this.wakelock = const WakelockService(),
    this.appInfo = const AppInfoService(),
    this.videoShare = const VideoShareService(),
    this.videoFrames = const VideoFrameService(),
    this.sessionClock,
  });

  final SettingsController settings;
  final LiftRepository lifts;
  final WorkoutRepository workouts;
  final QualifierRepository qualifiers;
  final List<CameraDescription> cameras;
  final RecordingProcessor recordingProcessor;
  final DataTransferService dataTransfer;
  final CuePlayer cuePlayer;
  final WakelockService wakelock;
  final AppInfoService appInfo;
  final VideoShareService videoShare;
  final VideoFrameService videoFrames;

  /// Time source for workout sessions. Null uses a real stopwatch; tests and
  /// the store screenshots pass a fixed clock.
  final SessionClock Function()? sessionClock;
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.dependencies, required super.child});

  final AppDependencies dependencies;

  static AppDependencies of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope found in context');
    return scope!.dependencies;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      oldWidget.dependencies != dependencies;
}
