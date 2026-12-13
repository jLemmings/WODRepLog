import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../domain/bar_path.dart';
import '../../l10n/app_localizations.dart';
import '../../services/recording_processor.dart';
import '../../theme.dart';
import '../common/widgets.dart';
import 'bar_path_painter.dart';

/// Plays the lift back with its bar path and shows how straight it was.
class BarPathResultScreen extends StatefulWidget {
  const BarPathResultScreen({
    super.key,
    required this.path,
    required this.outcome,
  });

  final BarPath path;
  final RecordingOutcome outcome;

  @override
  State<BarPathResultScreen> createState() => _BarPathResultScreenState();
}

class _BarPathResultScreenState extends State<BarPathResultScreen> {
  VideoPlayerController? _video;

  /// The path is in the video unless burning it in failed; then it is drawn
  /// over the playback instead.
  bool get _pathInVideo =>
      widget.outcome.kind == RecordingOutcomeKind.savedWithOverlay;

  @override
  void initState() {
    super.initState();
    final path = widget.outcome.videoPath ?? widget.outcome.localPath;
    if (path != null) {
      final video = VideoPlayerController.file(File(path));
      _video = video;
      unawaited(
        video.initialize().then((_) async {
          if (!mounted) return;
          await video.setLooping(true);
          await video.play();
          setState(() {});
        }),
      );
    }
  }

  @override
  void dispose() {
    unawaited(_video?.dispose());
    // The gallery has its own copy; the one kept for playback can go. A
    // video that only exists here (gallery save failed) is left alone.
    final kept = widget.outcome.videoPath;
    if (kept != null && widget.outcome.isInGallery) {
      File(kept).delete().ignore();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final stats = widget.path.stats;
    final locale = l10n.localeName;
    final video = _video;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.barPathTitle.toUpperCase(),
          style: Chalk.label.copyWith(color: Chalk.ink),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: [
          if (video != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ColoredBox(
                color: Colors.black,
                child: ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: video,
                  builder: (context, value, _) {
                    if (!value.isInitialized) {
                      return const AspectRatio(
                        aspectRatio: 9 / 16,
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    return GestureDetector(
                      onTap: () => value.isPlaying ? video.pause() : video.play(),
                      child: AspectRatio(
                        aspectRatio: value.aspectRatio,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            VideoPlayer(video),
                            if (!_pathInVideo)
                              CustomPaint(
                                painter: BarPathPainter(
                                  points: widget.path.points,
                                  sourceAspect: widget.path.frameAspect,
                                  upTo: value.position,
                                ),
                              ),
                            if (!value.isPlaying)
                              const Center(
                                child: Icon(
                                  Icons.play_circle_fill_rounded,
                                  size: 64,
                                  color: Colors.white70,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          const SizedBox(height: 12),
          Text(_savedMessage(l10n), style: Chalk.caption),
          const SizedBox(height: 24),
          if (stats == null)
            Text(l10n.barPathNoData, style: Chalk.caption)
          else ...[
            const InkRule(),
            _StatRow(
              label: l10n.barPathHorizontalRange,
              value: formatCm(stats.horizontalRangeCm, locale),
              emphasized: true,
            ),
            _StatRow(
              label: l10n.barPathMaxLeft,
              value: formatCm(stats.maxLeftCm, locale),
            ),
            _StatRow(
              label: l10n.barPathMaxRight,
              value: formatCm(stats.maxRightCm, locale),
            ),
            _StatRow(
              label: l10n.barPathVerticalTravel,
              value: formatCm(stats.verticalTravelCm, locale),
            ),
            _StatRow(
              label: l10n.barPathPeakSpeed,
              value: formatSpeed(stats.peakSpeedMetersPerSecond, locale),
            ),
            const SizedBox(height: 12),
            Text(l10n.barPathPlateNote, style: Chalk.caption),
          ],
          const SizedBox(height: 28),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.videocam_rounded),
            label: Text(l10n.barPathFilmAgain),
          ),
        ],
      ),
    );
  }

  String _savedMessage(AppLocalizations l10n) {
    final outcome = widget.outcome;
    return switch (outcome.kind) {
      RecordingOutcomeKind.savedWithOverlay => l10n.videoSaved,
      RecordingOutcomeKind.savedPlain => l10n.videoSavedPlain,
      RecordingOutcomeKind.savedWithoutOverlay => l10n.videoSavedWithoutOverlay,
      RecordingOutcomeKind.keptLocally => l10n.videoKeptLocally(
        outcome.localPath ?? '',
      ),
    };
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Chalk.line)),
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
          Text(
            value,
            style: Chalk.numerals(
              emphasized ? 30 : 22,
              color: emphasized ? Chalk.accentText : Chalk.ink,
            ),
          ),
        ],
      ),
    );
  }
}
