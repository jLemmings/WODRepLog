import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../application/plate_tracker.dart';
import '../../domain/bar_path.dart';
import '../../domain/overlay_lines.dart';
import '../../l10n/app_localizations.dart';
import '../../services/recording_processor.dart';
import '../../theme.dart';
import '../common/widgets.dart';
import 'bar_path_painter.dart';
import 'bar_path_result_screen.dart';

/// Films a lift from the side and follows the plate live: the camera finds
/// the plate by itself (or the one the user taps), draws the bar path over
/// the preview while recording, and burns it into the saved video.
class BarPathScreen extends StatefulWidget {
  const BarPathScreen({super.key});

  @override
  State<BarPathScreen> createState() => _BarPathScreenState();
}

class _BarPathScreenState extends State<BarPathScreen>
    with WidgetsBindingObserver {
  /// Frames are analysed at most this often (about 16 per second), which is
  /// plenty for a bar path and keeps the UI smooth.
  static const _frameInterval = Duration(milliseconds: 60);

  late AppDependencies _deps;
  bool _initialized = false;
  CameraController? _camera;
  String? _cameraError;
  bool _cameraBusy = false;
  bool _cameraRequested = false;

  final _tracker = PlateTracker();
  final _clock = Stopwatch()..start();
  Duration _lastFrameAt = -_frameInterval;
  bool _analysing = false;
  double _frameAspect = 9 / 16;

  bool _isRecording = false;
  bool _isProcessing = false;
  Stopwatch? _recordingClock;
  BarPathBuilder? _builder;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The analysis assumes an upright phone, like the preview.
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _deps = AppScope.of(context);
    if (_initialized) return;
    _initialized = true;
    unawaited(_initializeCamera());
    unawaited(_deps.wakelock.enable());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      if (_isRecording) {
        unawaited(_stopRecording());
      } else if (!_isProcessing) {
        final camera = _camera;
        _camera = null;
        unawaited(camera?.dispose());
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_camera == null && !_isProcessing && !_cameraBusy) {
        unawaited(_initializeCamera());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_camera?.dispose());
    unawaited(_deps.wakelock.disable());
    SystemChrome.setPreferredOrientations(const []);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  /// Opens the back camera. Calls made while a setup runs are queued, never
  /// run in parallel (CameraX rejects a second controller).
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
    final description = cameras.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final previous = _camera;
    _camera = null;
    await previous?.dispose();

    CameraException? failure;
    for (final preset in const [
      ResolutionPreset.high,
      ResolutionPreset.medium,
    ]) {
      final controller = CameraController(
        description,
        preset,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      try {
        await controller.initialize();
      } on CameraException catch (error) {
        failure = error;
        await controller.dispose();
        if (error.code.contains('AccessDenied')) break;
        continue;
      }
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _tracker.reset();
      setState(() {
        _camera = controller;
        _cameraError = null;
      });
      await _startAnalysis();
      return;
    }
    if (!mounted) return;
    setState(() => _cameraError = failure?.description ?? failure?.code ?? '');
  }

  /// Streams preview frames to the tracker, so the plate is found before
  /// recording starts.
  Future<void> _startAnalysis() async {
    final camera = _camera;
    if (camera == null || camera.value.isStreamingImages) return;
    try {
      await camera.startImageStream(_onFrame);
    } on CameraException {
      // Without frames there is no live tracking, but filming still works.
    }
  }

  void _onFrame(CameraImage image) {
    final camera = _camera;
    if (camera == null || _analysing) return;
    final now = _clock.elapsed;
    if (now - _lastFrameAt < _frameInterval) return;
    _lastFrameAt = now;
    _analysing = true;
    try {
      final plane = image.planes.first;
      final frame = LumaFrame.fromPlane(
        bytes: plane.bytes,
        width: image.width,
        height: image.height,
        bytesPerRow: plane.bytesPerRow,
        rotationDegrees: camera.description.sensorOrientation,
      );
      _frameAspect = frame.aspect;
      final circle = _tracker.update(frame);
      final recordingClock = _recordingClock;
      if (_isRecording && recordingClock != null && circle != null) {
        (_builder ??= BarPathBuilder(
          frameAspect: frame.aspect,
        )).add(recordingClock.elapsed, circle.x, circle.y, circle.radius);
      }
      if (mounted) setState(() {});
    } finally {
      _analysing = false;
    }
  }

  Future<void> _startRecording() async {
    final camera = _camera;
    if (camera == null || _isRecording || _isProcessing) return;
    final l10n = AppLocalizations.of(context);
    try {
      if (camera.value.isStreamingImages) await camera.stopImageStream();
      _builder = null;
      // The same frames keep feeding the tracker while the video records.
      await camera.startVideoRecording(onAvailable: _onFrame);
    } on CameraException catch (error) {
      if (!mounted) return;
      showMessage(
        context,
        l10n.errorStartingRecording(error.description ?? error.code),
      );
      await _startAnalysis();
      return;
    }
    _recordingClock = Stopwatch()..start();
    setState(() => _isRecording = true);
  }

  Future<void> _stopRecording() async {
    final camera = _camera;
    if (camera == null || !_isRecording) return;
    final l10n = AppLocalizations.of(context);
    _recordingClock?.stop();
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
        await _startAnalysis();
      }
      return;
    }

    final path = _builder?.build() ?? BarPath.empty;
    final stats = path.stats;
    final locale = l10n.localeName;
    final outcome = await _deps.recordingProcessor.process(
      recordedPath: file.path,
      keepVideo: true,
      // The result screen offers both versions for YouTube.
      keepOriginal: true,
      buildRequest: (input, output) => VideoOverlayRequest(
        inputPath: input,
        outputPath: output,
        metadataLines: [
          if (stats != null) ...[
            OverlayLine(
              l10n.barPathHorizontalRange,
              formatCm(stats.horizontalRangeCm, locale),
            ),
            OverlayLine(
              l10n.barPathPeakSpeed,
              formatSpeed(stats.peakSpeedMetersPerSecond, locale),
            ),
          ],
        ],
        timerFrames: const [],
        barPath: path.points,
        barPathAspect: path.frameAspect,
      ),
    );
    if (!mounted) {
      for (final kept in [?outcome.videoPath, ?outcome.originalPath]) {
        await _deps.recordingProcessor.discard(kept);
      }
      return;
    }
    setState(() => _isProcessing = false);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => BarPathResultScreen(path: path, outcome: outcome),
      ),
    );
    if (!mounted) return;
    _tracker.reset();
    _builder = null;
    if (_camera == null) {
      unawaited(_initializeCamera());
    } else {
      await _startAnalysis();
    }
  }

  /// A tap on the preview picks the plate there.
  void _onTap(Offset position, Size size) {
    final factor = _frameAspect / (size.width / size.height);
    var x = position.dx / size.width;
    if (_isFrontCamera) x = 1 - x;
    _tracker.selectNear(0.5 + (x - 0.5) / factor, position.dy / size.height);
  }

  bool get _isFrontCamera =>
      _camera?.description.lensDirection == CameraLensDirection.front;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final camera = _camera;

    if (_cameraError != null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                    onPressed: () {
                      setState(() => _cameraError = null);
                      unawaited(_initializeCamera());
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l10n.tryAgain),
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
            : _buildCamera(context, camera),
      ),
    );
  }

  Widget _buildCamera(BuildContext context, CameraController camera) {
    final l10n = AppLocalizations.of(context);
    // Portrait box with the preview's proportions; the path is painted in
    // the same box, so it lines up with the picture.
    final previewSize = camera.value.previewSize ?? const Size(1280, 720);
    final box = Size(previewSize.shortestSide, previewSize.longestSide);
    final state = _tracker.state;
    final plate =
        _tracker.current ??
        (_tracker.candidates.isEmpty ? null : _tracker.candidates.first);
    final points = _builder?.points ?? const <BarPathPoint>[];
    final stats = _isRecording ? _builder?.build().stats : null;

    final hint = switch (state) {
      PlateTrackState.searching => l10n.barPathSearching,
      PlateTrackState.locked => l10n.barPathFound,
      PlateTrackState.lost => l10n.barPathLost,
    };

    return Stack(
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: box.width,
            height: box.height,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) => _onTap(details.localPosition, box),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CameraPreview(camera),
                  CustomPaint(
                    painter: BarPathPainter(
                      points: points,
                      sourceAspect: _frameAspect,
                      plate: plate,
                      plateLocked: state == PlateTrackState.locked,
                      mirror: _isFrontCamera,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!_isRecording && !_isProcessing)
                  IconButton.filled(
                    style: _cameraButtonStyle,
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                const SizedBox(width: 8),
                Expanded(child: _Chip(text: hint)),
              ],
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
                  if (stats != null) ...[
                    _Chip(
                      text:
                          '${l10n.barPathHorizontalRange}: '
                          '${formatCm(stats.horizontalRangeCm, l10n.localeName)}',
                    ),
                    const SizedBox(height: 14),
                  ],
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
          ColoredBox(
            color: const Color(0x99000000),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    l10n.barPathProcessing,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

final ButtonStyle _cameraButtonStyle = IconButton.styleFrom(
  backgroundColor: Colors.black.withValues(alpha: 0.55),
  foregroundColor: Colors.white,
  fixedSize: const Size(48, 48),
);

class _Chip extends StatelessWidget {
  const _Chip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: label,
          child: GestureDetector(
            onTap: onPressed,
            child: Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
              ),
              alignment: Alignment.center,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: isRecording ? 30 : 58,
                height: isRecording ? 30 : 58,
                decoration: BoxDecoration(
                  color: Chalk.accent,
                  borderRadius: BorderRadius.circular(isRecording ? 6 : 29),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }
}
