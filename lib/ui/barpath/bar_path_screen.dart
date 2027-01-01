import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../common/widgets.dart';
import 'bar_path_pick_screen.dart';

/// Films a lift from the side. Nothing is analysed while filming: after
/// stopping, the user taps the plate on the recording and the whole video is
/// analysed (see [BarPathPickScreen]).
class BarPathScreen extends StatefulWidget {
  const BarPathScreen({super.key});

  @override
  State<BarPathScreen> createState() => _BarPathScreenState();
}

class _BarPathScreenState extends State<BarPathScreen>
    with WidgetsBindingObserver {
  late AppDependencies _deps;
  bool _initialized = false;
  CameraController? _camera;
  int _cameraIndex = 0;
  String? _cameraError;
  bool _cameraBusy = false;
  bool _cameraRequested = false;

  bool _isRecording = false;
  bool _isStopping = false;

  /// While the recording is being analysed the camera stays closed.
  bool _pickerOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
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
      if (_isRecording) {
        unawaited(_stopRecording());
      } else if (!_isStopping) {
        final camera = _camera;
        _camera = null;
        unawaited(camera?.dispose());
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_camera == null && !_isStopping && !_cameraBusy && !_pickerOpen) {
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

  /// Opens the selected camera. Calls made while a setup runs are queued,
  /// never run in parallel (CameraX rejects a second controller).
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
        if (error.code.contains('AccessDenied')) break;
        continue;
      }
      if (!mounted || _pickerOpen) {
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

  Future<void> _switchCamera() async {
    if (_isRecording || _deps.cameras.length < 2) return;
    _cameraIndex = (_cameraIndex + 1) % _deps.cameras.length;
    await _initializeCamera();
  }

  Future<void> _startRecording() async {
    final camera = _camera;
    if (camera == null || _isRecording || _isStopping) return;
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
    setState(() => _isRecording = true);
  }

  Future<void> _stopRecording() async {
    final camera = _camera;
    if (camera == null || !_isRecording) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _isRecording = false;
      _isStopping = true;
    });

    XFile file;
    try {
      file = await camera.stopVideoRecording();
    } on CameraException catch (error) {
      if (mounted) {
        setState(() => _isStopping = false);
        showMessage(
          context,
          l10n.errorStoppingRecording(error.description ?? error.code),
        );
      }
      return;
    }
    if (!mounted) return;

    // The camera is closed while the recording is analysed: decoding the
    // video needs the phone's video hardware too.
    _pickerOpen = true;
    _camera = null;
    await camera.dispose();
    if (!mounted) return;
    setState(() => _isStopping = false);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => BarPathPickScreen(videoPath: file.path),
      ),
    );
    _pickerOpen = false;
    if (mounted) unawaited(_initializeCamera());
  }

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
      canPop: !_isRecording && !_isStopping,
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
    final previewSize = camera.value.previewSize ?? const Size(1280, 720);
    final box = Size(previewSize.shortestSide, previewSize.longestSide);
    final idle = !_isRecording && !_isStopping;

    return Stack(
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: box.width,
            height: box.height,
            child: CameraPreview(camera),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (idle)
                  IconButton.filled(
                    style: _cameraButtonStyle,
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                const SizedBox(width: 8),
                Expanded(child: _Chip(text: l10n.barPathFilmHint)),
                const SizedBox(width: 8),
                if (idle && _deps.cameras.length > 1)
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
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: _RecordButton(
                isRecording: _isRecording,
                label: _isRecording ? l10n.stop : l10n.start,
                onPressed: _isStopping
                    ? null
                    : _isRecording
                    ? _stopRecording
                    : _startRecording,
              ),
            ),
          ),
        ),
        if (_isStopping)
          const ColoredBox(
            color: Color(0x99000000),
            child: Center(child: CircularProgressIndicator()),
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
    // The label is part of the button, like on the workout recorder.
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onPressed,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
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
        ),
      ),
    );
  }
}
