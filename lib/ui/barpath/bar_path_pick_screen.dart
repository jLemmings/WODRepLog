import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../app_scope.dart';
import '../../application/bar_path_analyzer.dart';
import '../../application/bar_path_job.dart';
import '../../application/decoded_frames.dart';
import '../../application/plate_tracker.dart';
import '../../domain/bar_path.dart';
import '../../domain/overlay_lines.dart';
import '../../l10n/app_localizations.dart';
import '../../services/recording_processor.dart';
import '../../theme.dart';
import '../common/widgets.dart';
import 'bar_path_painter.dart';
import 'bar_path_result_screen.dart';

/// Runs the analysis; tests replace it to skip the isolate.
typedef BarPathAnalysisRunner = Future<BarPath> Function(
  DecodedFrames frames, {
  required int startIndex,
  required PlateCircle plate,
  required int firstIndex,
  required int lastIndex,
  void Function(double progress)? onProgress,
});

enum _Stage { preparing, picking, analysing, saving }

/// After filming: the user scrubs to a frame, taps the plate, optionally
/// trims the clip to the lift, and the whole video is analysed.
class BarPathPickScreen extends StatefulWidget {
  const BarPathPickScreen({
    super.key,
    required this.videoPath,
    this.runAnalysis = analyzeBarPathInBackground,
  });

  /// The tappable video, for tests.
  static const videoKey = ValueKey('bar-path-video');

  /// The recording; this screen owns it until it is handed to the gallery.
  final String videoPath;
  final BarPathAnalysisRunner runAnalysis;

  @override
  State<BarPathPickScreen> createState() => _BarPathPickScreenState();
}

class _BarPathPickScreenState extends State<BarPathPickScreen> {
  late AppDependencies _deps;
  bool _started = false;

  VideoPlayerController? _video;
  DecodedFrames? _frames;
  FrameReader? _reader;
  _Stage _stage = _Stage.preparing;
  double _progress = 0;
  String? _error;

  PlateCircle? _plate;
  int? _plateFrame;
  RangeValues? _trim;

  /// Set once the recording went to the processor, which then owns it.
  bool _handedOff = false;

  String get _framesPath => '${widget.videoPath}.frames';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _deps = AppScope.of(context);
    if (_started) return;
    _started = true;
    unawaited(_openVideo());
    unawaited(_decode());
  }

  @override
  void dispose() {
    unawaited(_video?.dispose());
    _reader?.close();
    _deleteQuietly(_framesPath);
    if (!_handedOff) _deleteQuietly(widget.videoPath);
    super.dispose();
  }

  Future<void> _openVideo() async {
    final video = VideoPlayerController.file(File(widget.videoPath));
    _video = video;
    try {
      await video.initialize();
      await video.pause();
    } on PlatformException {
      // Without playback the frames can still be picked once decoded.
    }
    if (mounted) setState(() {});
  }

  Future<void> _decode() async {
    final l10n = AppLocalizations.of(context);
    try {
      final frames = await _deps.videoFrames.decode(
        widget.videoPath,
        outputPath: _framesPath,
        onProgress: (value) {
          if (mounted) setState(() => _progress = value);
        },
      );
      if (!mounted) return;
      if (frames.length == 0) {
        setState(() => _error = l10n.barPathDecodeFailed('0 frames'));
        return;
      }
      setState(() {
        _frames = frames;
        _reader = frames.open();
        _trim = RangeValues(0, _seconds(frames.timeOf(frames.length - 1)));
        _stage = _Stage.picking;
      });
    } on MissingPluginException {
      if (mounted) setState(() => _error = l10n.barPathUnsupported);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _error = l10n.barPathDecodeFailed(error.message ?? error.code),
        );
      }
    }
  }

  /// The decoded frame that is on screen.
  int get _currentFrame {
    final frames = _frames!;
    final video = _video;
    if (video == null || !video.value.isInitialized) return 0;
    return frames.indexAt(video.value.position);
  }

  void _onTap(Offset position, Size size) {
    final reader = _reader;
    if (reader == null || _stage != _Stage.picking) return;
    unawaited(_video?.pause());
    final index = _currentFrame;
    final plate = const BarPathAnalyzer().plateAt(
      reader.read(index),
      position.dx / size.width,
      position.dy / size.height,
    );
    if (plate == null) {
      showMessage(context, AppLocalizations.of(context).barPathNoPlateThere);
      return;
    }
    setState(() {
      _plate = plate;
      _plateFrame = index;
    });
  }

  Future<void> _stepFrame(int delta) async {
    final frames = _frames;
    final video = _video;
    if (frames == null || video == null) return;
    final index = (_currentFrame + delta).clamp(0, frames.length - 1);
    await video.pause();
    await video.seekTo(frames.timeOf(index));
  }

  Future<void> _analyse() async {
    final frames = _frames;
    final plate = _plate;
    final plateFrame = _plateFrame;
    final trim = _trim;
    if (frames == null || plate == null || plateFrame == null || trim == null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final first = frames.indexAt(_duration(trim.start));
    final last = frames.indexAt(_duration(trim.end));
    if (plateFrame < first || plateFrame > last) {
      showMessage(context, l10n.barPathPlateOutsideRange);
      return;
    }
    await _video?.pause();
    setState(() {
      _stage = _Stage.analysing;
      _progress = 0;
    });
    final path = await widget.runAnalysis(
      frames,
      startIndex: plateFrame,
      plate: plate,
      firstIndex: first,
      lastIndex: last,
      onProgress: (value) {
        if (mounted) setState(() => _progress = value);
      },
    );
    if (!mounted) return;
    setState(() => _stage = _Stage.saving);
    // The player lets go of the file before it is moved to the gallery.
    final video = _video;
    _video = null;
    await video?.dispose();
    _handedOff = true;
    final outcome = await _save(path, l10n);
    if (!mounted) {
      for (final kept in [?outcome.videoPath, ?outcome.originalPath]) {
        await _deps.recordingProcessor.discard(kept);
      }
      return;
    }
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) => BarPathResultScreen(path: path, outcome: outcome),
      ),
    );
  }

  /// Burns the path into the video and saves it to the gallery.
  Future<RecordingOutcome> _save(BarPath path, AppLocalizations l10n) {
    final stats = path.stats;
    final locale = l10n.localeName;
    return _deps.recordingProcessor.process(
      recordedPath: widget.videoPath,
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
  }

  Future<void> _confirmDiscard() async {
    final l10n = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.barPathDiscardTitle),
        content: Text(l10n.barPathDiscardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.discard),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  static double _seconds(Duration time) => time.inMicroseconds / 1000000;

  static Duration _duration(double seconds) =>
      Duration(microseconds: (seconds * 1000000).round());

  static String _formatTime(double seconds) {
    final whole = seconds.floor();
    final tenths = ((seconds - whole) * 10).floor();
    final minutes = whole ~/ 60;
    final rest = (whole % 60).toString().padLeft(2, '0');
    return '$minutes:$rest.$tenths';
  }

  static void _deleteQuietly(String path) {
    final file = File(path);
    if (file.existsSync()) {
      try {
        file.deleteSync();
      } on FileSystemException {
        // Best effort cleanup.
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final busy = _stage == _Stage.analysing || _stage == _Stage.saving;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || busy) return;
        if (_error != null) {
          Navigator.of(context).pop();
        } else {
          unawaited(_confirmDiscard());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !busy,
          title: Text(
            l10n.barPathPickTitle.toUpperCase(),
            style: Chalk.label.copyWith(color: Chalk.ink),
          ),
          centerTitle: true,
        ),
        body: _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: Chalk.headline(22),
                  ),
                ),
              )
            : Stack(
                children: [
                  Column(
                    children: [
                      Expanded(child: _buildVideo()),
                      _buildControls(l10n),
                    ],
                  ),
                  if (busy) _buildBusy(l10n),
                ],
              ),
      ),
    );
  }

  Widget _buildVideo() {
    final video = _video;
    final frames = _frames;
    // The decoded frames are upright, so their shape is the video's shape
    // on screen; until then the player's guess is used.
    final aspect =
        frames?.aspect ??
        (video != null && video.value.isInitialized
            ? video.value.aspectRatio
            : 9 / 16);
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: AspectRatio(
          aspectRatio: aspect,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              return GestureDetector(
                key: BarPathPickScreen.videoKey,
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) => _onTap(details.localPosition, size),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (video != null && video.value.isInitialized)
                      VideoPlayer(video),
                    if (video != null && frames != null)
                      ValueListenableBuilder<VideoPlayerValue>(
                        valueListenable: video,
                        builder: (context, value, _) {
                          final showPlate =
                              _plate != null && _currentFrame == _plateFrame;
                          return CustomPaint(
                            painter: BarPathPainter(
                              points: const [],
                              sourceAspect: frames.aspect,
                              plate: showPlate ? _plate : null,
                              plateLocked: true,
                            ),
                          );
                        },
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildControls(AppLocalizations l10n) {
    final video = _video;
    final frames = _frames;
    final trim = _trim;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_stage == _Stage.preparing) ...[
              Text(l10n.barPathPreparing, style: Chalk.caption),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: _progress),
            ] else ...[
              Text(
                _plate == null
                    ? l10n.barPathPickHint
                    : l10n.barPathPlateSelected,
                style: Chalk.caption,
              ),
              if (video != null && video.value.isInitialized && frames != null)
                ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: video,
                  builder: (context, value, _) {
                    final max = _seconds(value.duration);
                    final position = _seconds(value.position)
                        .clamp(0.0, max)
                        .toDouble();
                    return Row(
                      children: [
                        IconButton(
                          tooltip: l10n.barPathPreviousFrame,
                          icon: const Icon(Icons.chevron_left_rounded),
                          onPressed: () => _stepFrame(-1),
                        ),
                        Expanded(
                          child: Slider(
                            value: position,
                            max: max <= 0 ? 1 : max,
                            onChanged: (seconds) {
                              unawaited(video.pause());
                              unawaited(video.seekTo(_duration(seconds)));
                            },
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.barPathNextFrame,
                          icon: const Icon(Icons.chevron_right_rounded),
                          onPressed: () => _stepFrame(1),
                        ),
                      ],
                    );
                  },
                ),
              if (trim != null && frames != null) ...[
                Text(
                  l10n.barPathTrim(
                    _formatTime(trim.start),
                    _formatTime(trim.end),
                  ),
                  style: Chalk.caption,
                ),
                RangeSlider(
                  values: trim,
                  max: _seconds(frames.timeOf(frames.length - 1)) <= 0
                      ? 1
                      : _seconds(frames.timeOf(frames.length - 1)),
                  onChanged: (values) => setState(() => _trim = values),
                ),
              ],
              const SizedBox(height: 4),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: _plate == null ? null : _analyse,
                icon: const Icon(Icons.timeline_rounded),
                label: Text(l10n.barPathAnalyse),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBusy(AppLocalizations l10n) {
    final analysing = _stage == _Stage.analysing;
    return Positioned.fill(
      child: ColoredBox(
        color: const Color(0xCC000000),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (analysing)
                  LinearProgressIndicator(value: _progress)
                else
                  const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  analysing ? l10n.barPathAnalysing : l10n.barPathProcessing,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
