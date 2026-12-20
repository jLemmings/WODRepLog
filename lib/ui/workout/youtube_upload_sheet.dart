import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../l10n/app_localizations.dart';
import '../../services/recording_processor.dart';
import '../../theme.dart';
import '../common/widgets.dart';

/// Which version of a recording goes to YouTube.
enum YouTubeUploadChoice { withOverlay, withoutOverlay }

/// Asks whether to upload the recording to YouTube, and which version when
/// both exist. Returns null for "Not now".
Future<YouTubeUploadChoice?> showYouTubeUploadSheet(
  BuildContext context, {
  required bool hasOverlayVersion,
}) {
  return showModalBottomSheet<YouTubeUploadChoice>(
    context: context,
    isScrollControlled: true,
    builder: (context) =>
        _YouTubeUploadSheet(hasOverlayVersion: hasOverlayVersion),
  );
}

/// Offers the kept videos of [outcome] for upload, then cleans up: the
/// chosen video moves to the shared folder (YouTube reads it later), every
/// other kept file is deleted.
Future<void> offerYouTubeUpload(
  BuildContext context, {
  required RecordingOutcome outcome,
  String? title,
}) async {
  final deps = AppScope.of(context);
  final processor = deps.recordingProcessor;
  final video = outcome.videoPath;
  final original = outcome.originalPath;
  if (video == null) return;

  final hasOverlay = original != null;
  final choice = await showYouTubeUploadSheet(
    context,
    hasOverlayVersion: hasOverlay,
  );
  final chosen = switch (choice) {
    null => null,
    YouTubeUploadChoice.withoutOverlay when hasOverlay => original,
    _ => video,
  };

  for (final path in [video, ?original]) {
    if (path != chosen) await processor.discard(path);
  }
  if (chosen == null || !context.mounted) return;
  await shareRecordingToYouTube(context, path: chosen, title: title);
}

/// Hands [path] to YouTube from the shared folder. With [copy] the file
/// stays where it is (still in use); otherwise it moves.
Future<void> shareRecordingToYouTube(
  BuildContext context, {
  required String path,
  String? title,
  bool copy = false,
}) async {
  final deps = AppScope.of(context);
  final l10n = AppLocalizations.of(context);
  try {
    final shared = await deps.recordingProcessor.keepForSharing(
      path,
      copy: copy,
    );
    await deps.videoShare.shareToYouTube(shared, title: title);
  } catch (error) {
    if (context.mounted) {
      showMessage(context, l10n.youtubeShareFailed('$error'));
    }
  }
}

class _YouTubeUploadSheet extends StatelessWidget {
  const _YouTubeUploadSheet({required this.hasOverlayVersion});

  final bool hasOverlayVersion;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void choose(YouTubeUploadChoice choice) =>
        Navigator.of(context).pop(choice);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.youtubeUploadTitle,
              style: Chalk.headline(30)
                  .copyWith(color: Chalk.ink, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(l10n.youtubeUploadBody, style: TextStyle(color: Chalk.muted)),
            const SizedBox(height: 20),
            if (hasOverlayVersion) ...[
              FilledButton.icon(
                onPressed: () => choose(YouTubeUploadChoice.withOverlay),
                icon: const Icon(Icons.layers_rounded),
                label: Text(l10n.youtubeWithOverlay),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => choose(YouTubeUploadChoice.withoutOverlay),
                icon: const Icon(Icons.videocam_rounded),
                label: Text(l10n.youtubeWithoutOverlay),
              ),
            ] else
              FilledButton.icon(
                onPressed: () => choose(YouTubeUploadChoice.withOverlay),
                icon: const Icon(Icons.upload_rounded),
                label: Text(l10n.youtubeUploadVideo),
              ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.notNow),
            ),
          ],
        ),
      ),
    );
  }
}
