import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../application/workout_session_controller.dart';
import '../../domain/overlay_lines.dart';
import '../../l10n/app_localizations.dart';
import '../../services/recording_processor.dart';
import '../../theme.dart';
import '../common/widgets.dart';
import '../qualifiers/qualifier_session.dart';
import 'overlay_panel.dart';
import 'result_sheet.dart';
import 'session_widgets.dart';
import 'workout_labels.dart';
import 'youtube_upload_sheet.dart';

/// Films a workout with the timer and athlete details overlaid. The same
/// session timeline drives the live overlay and the burned-in one.
class RecorderScreen extends StatefulWidget {
  const RecorderScreen({super.key, required this.setup});

  final SessionSetup setup;

  @override
  State<RecorderScreen> createState() => _RecorderScreenState();
}

class _RecorderScreenState extends State<RecorderScreen>
    with WidgetsBindingObserver {
  late AppDependencies _deps;
  bool _initialized = false;
  CameraController? _camera;
  int _cameraIndex = 0;
  String? _cameraError;
  WorkoutSessionController? _session;
  bool _isRecording = false;
  bool _isProcessing = false;

  /// Camera setup runs one at a time. CameraX rejects a second controller
  /// while the first still holds the camera ("No supported surface
  /// combination"), which happened when the permission prompt paused and
  /// resumed the app during setup.
  bool _cameraBusy = false;
  bool _cameraRequested = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _deps = AppScope.of(context);
    if (_initialized) return;
    _initialized = true;
    final backIndex = _deps.cameras.indexWhere(
      (camera) => camera.lensDirection == CameraLensDirection.back,
    );
    _cameraIndex = backIndex < 0 ? 0 : backIndex;
    unawaited(_initializeCamera());
    unawaited(_deps.wakelock.enable());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      // The camera is released in the background; finish the take first so
      // the recording is kept.
      if (_isRecording) {
        unawaited(_stopRecording());
      } else if (!_isProcessing) {
        final camera = _camera;
        _camera = null;
        unawaited(camera?.dispose());
      }
    } else if (state == AppLifecycleState.resumed) {
      _session?.update();
      // A setup still in progress (e.g. waiting for the permission prompt)
      // finishes on its own; starting another would fight over the camera.
      if (_camera == null && !_isProcessing && !_cameraBusy) {
        unawaited(_initializeCamera());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session?.dispose();
    unawaited(_camera?.dispose());
    unawaited(_deps.wakelock.disable());
    unawaited(_deps.cuePlayer.stop());
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  /// Opens the selected camera. Calls made while a setup is running are
  /// queued and run after it, never in parallel.
  Future<void> _initializeCamera() async {
    _cameraRequested = true;
    if (_cameraBusy) return;
    _cameraBusy = true;
    try {
      while (_cameraRequested && mounted) {
        _cameraRequested = false;
        await _openCamera();
      }
    } finally {
      _cameraBusy = false;
    }
  }

  Future<void> _openCamera() async {
    final cameras = _deps.cameras;
    if (cameras.isEmpty) {
      setState(() => _cameraError = '');
      return;
    }
    final previous = _camera;
    _camera = null;
    await previous?.dispose();

    // Some devices cannot run preview, photo, analysis and video streams at
    // 720p together; fall back to a lower resolution before giving up.
    CameraException? failure;
    for (final preset in const [
      ResolutionPreset.high,
      ResolutionPreset.medium,
    ]) {
      final controller = CameraController(cameras[_cameraIndex], preset);
      try {
        await controller.initialize();
      } on CameraException catch (error) {
        failure = error;
        await controller.dispose();
        // A denied permission will not change with a lower resolution.
        if (error.code.contains('AccessDenied')) break;
        continue;
      }
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _camera = controller;
        _cameraError = null;
      });
      return;
    }
    if (!mounted) return;
    setState(() => _cameraError = failure?.description ?? failure?.code ?? '');
  }

  void _retryCamera() {
    setState(() => _cameraError = null);
    unawaited(_initializeCamera());
  }

  Future<void> _switchCamera() async {
    if (_isRecording || _deps.cameras.length < 2) return;
    _cameraIndex = (_cameraIndex + 1) % _deps.cameras.length;
    await _initializeCamera();
  }

  Future<void> _startRecording() async {
    final camera = _camera;
    if (camera == null || _isRecording || _isProcessing) return;
    final l10n = AppLocalizations.of(context);
    try {
      await camera.startVideoRecording();
    } on CameraException catch (error) {
      if (!mounted) return;
      showMessage(
        context,
        l10n.errorStartingRecording(error.description ?? error.code),
      );
      return;
    }
    final cuePlayer = _deps.cuePlayer;
    final session = WorkoutSessionController(
      configuration: widget.setup.configuration,
      countdownSeconds: widget.setup.countdownSeconds,
      clock: _deps.sessionClock?.call(),
      onCue: (cue) => unawaited(cuePlayer.play(cue)),
    );
    _session?.dispose();
    setState(() {
      _session = session;
      _isRecording = true;
    });
    session.start();
  }

  Future<void> _stopRecording() async {
    final camera = _camera;
    final session = _session;
    if (camera == null || session == null || !_isRecording) return;
    final l10n = AppLocalizations.of(context);
    final labels = overlayLabelsOf(l10n);

    session.finish();
    final duration = session.sessionDuration;
    setState(() {
      _isRecording = false;
      _isProcessing = true;
    });

    XFile file;
    try {
      file = await camera.stopVideoRecording();
    } on CameraException catch (error) {
      if (mounted) {
        setState(() => _isProcessing = false);
        showMessage(
          context,
          l10n.errorStoppingRecording(error.description ?? error.code),
        );
      }
      return;
    }

    final processor = _deps.recordingProcessor;
    // Both versions are kept for the YouTube offer after the result.
    final outcome = await processor.process(
      recordedPath: file.path,
      keepVideo: true,
      keepOriginal: true,
      buildRequest: (input, output) => VideoOverlayRequest(
        inputPath: input,
        outputPath: output,
        metadataLines: buildMetadataOverlayLines(
          athleteName: widget.setup.athleteName,
          eventName: widget.setup.eventName,
          workoutTitle: widget.setup.name,
          labels: labels,
        ),
        timerFrames: buildOverlayFrames(
          timeline: session.timeline,
          configuration: widget.setup.configuration,
          labels: labels,
          videoDuration: duration,
        ),
      ),
    );
    if (!mounted) {
      await _discardKept(outcome);
      return;
    }
    setState(() => _isProcessing = false);
    showMessage(context, switch (outcome.kind) {
      RecordingOutcomeKind.savedWithOverlay => l10n.videoSaved,
      RecordingOutcomeKind.savedPlain => l10n.videoSavedPlain,
      RecordingOutcomeKind.savedWithoutOverlay => l10n.videoSavedWithoutOverlay,
      RecordingOutcomeKind.keptLocally => l10n.videoKeptLocally(
        outcome.localPath ?? '',
      ),
    });

    if (widget.setup.qualifier != null) {
      await saveQualifierAttempt(
        context,
        setup: widget.setup,
        controller: session,
        videoSaved: outcome.isInGallery,
      );
    } else if (widget.setup.configuration != null) {
      final result = await showResultSheet(
        context,
        resultFromSession(
          setup: widget.setup,
          controller: session,
          videoSaved: outcome.isInGallery,
        ),
      );
      if (result != null) {
        await _deps.workouts.saveResult(result);
        if (mounted) showMessage(context, l10n.resultSaved);
      }
    }
    if (mounted) {
      final title = widget.setup.name.trim();
      await offerYouTubeUpload(
        context,
        outcome: outcome,
        title: title.isEmpty ? null : title,
      );
    } else {
      await _discardKept(outcome);
    }
    if (_camera == null && mounted) unawaited(_initializeCamera());
  }

  Future<void> _discardKept(RecordingOutcome outcome) async {
    for (final path in [?outcome.videoPath, ?outcome.originalPath]) {
      await _deps.recordingProcessor.discard(path);
    }
  }

  List<OverlayLine> _metadataLines(OverlayLabels labels) {
    return buildMetadataOverlayLines(
      athleteName: widget.setup.athleteName,
      eventName: widget.setup.eventName,
      workoutTitle: widget.setup.name,
      labels: labels,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final camera = _camera;

    if (_cameraError != null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _cameraError!.isEmpty
                      ? l10n.noCamera
                      : l10n.failedInitializeCamera,
                  textAlign: TextAlign.center,
                  style: Chalk.headline(26),
                ),
                if (_cameraError!.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _retryCamera,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l10n.tryAgain),
                  ),
                  // The raw platform message is long; keep it out of the way.
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(l10n.errorDetails, style: Chalk.caption),
                    children: [
                      SelectableText(
                        _cameraError!,
                        style: Chalk.caption.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: !_isRecording && !_isProcessing,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: camera == null || !camera.value.isInitialized
            ? const Center(child: CircularProgressIndicator())
            : _buildRecorder(context, camera),
      ),
    );
  }

  Widget _buildRecorder(BuildContext context, CameraController camera) {
    final l10n = AppLocalizations.of(context);
    final labels = overlayLabelsOf(l10n);
    final config = widget.setup.configuration;
    final previewSize = camera.value.previewSize;
    final session = _session;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (previewSize != null)
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: previewSize.width,
              height: previewSize.height,
              child: CameraPreview(camera),
            ),
          )
        else
          CameraPreview(camera),
        OverlayPanel(
          alignment: Alignment.bottomLeft,
          lines: _metadataLines(labels),
        ),
        if (session != null)
          ListenableBuilder(
            listenable: session,
            builder: (context, _) => OverlayPanel(
              alignment: Alignment.bottomRight,
              lines: buildTimerOverlayLines(
                configuration: config,
                state: session.state,
                labels: labels,
              ),
            ),
          ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                if (!_isRecording && !_isProcessing)
                  IconButton.filled(
                    style: _cameraButtonStyle,
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                const Spacer(),
                if (_isRecording || _isProcessing)
                  _RecordingBadge(
                    label: _isProcessing ? l10n.saving : l10n.rec,
                  ),
                const Spacer(),
                if (!_isRecording && !_isProcessing && _deps.cameras.length > 1)
                  IconButton.filled(
                    style: _cameraButtonStyle,
                    tooltip: l10n.switchCamera,
                    icon: const Icon(Icons.cameraswitch_rounded),
                    onPressed: _switchCamera,
                  ),
              ],
            ),
          ),
        ),
        // Round / finish controls sit under the REC badge: the bottom corners
        // belong to the overlay panels (which mirror the burned-in video).
        if (session != null && _isRecording)
          Align(
            alignment: Alignment.topCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(top: 72),
                child: ListenableBuilder(
                  listenable: session,
                  builder: (context, _) =>
                      ScoreControls(controller: session, compact: true),
                ),
              ),
            ),
          ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RecordButton(
                    isRecording: _isRecording,
                    label: _isRecording ? l10n.stop : l10n.start,
                    onPressed: _isProcessing
                        ? null
                        : _isRecording
                        ? _stopRecording
                        : _startRecording,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_isProcessing)
          const ColoredBox(
            color: Color(0x66000000),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }
}

class _RecordingBadge extends StatelessWidget {
  const _RecordingBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Chalk.accent,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.fiber_manual_record, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordButton extends StatelessWidget {
  const _RecordButton({
    required this.isRecording,
    required this.label,
    required this.onPressed,
  });

  final bool isRecording;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onPressed,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: enabled ? 0.1 : 0.04),
                border: Border.all(
                  color: Colors.white.withValues(alpha: enabled ? 0.25 : 0.08),
                  width: 2,
                ),
              ),
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: isRecording ? 34 : 56,
                  height: isRecording ? 34 : 56,
                  decoration: BoxDecoration(
                    color: isRecording ? Chalk.accent : Colors.white,
                    borderRadius: BorderRadius.circular(isRecording ? 10 : 999),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              label.toUpperCase(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: enabled ? 0.92 : 0.4),
                fontWeight: FontWeight.w900,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final ButtonStyle _cameraButtonStyle = IconButton.styleFrom(
  backgroundColor: Colors.black.withValues(alpha: 0.55),
  foregroundColor: Colors.white,
  fixedSize: const Size(48, 48),
);
