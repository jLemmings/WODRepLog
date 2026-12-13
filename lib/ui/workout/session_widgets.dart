import 'package:material_ui/material_ui.dart';

import '../../application/workout_session_controller.dart';
import '../../domain/workout_timer.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';

/// The start countdown, or the running clock: a label, huge digits, a thin
/// progress bar and a line of context underneath.
class SessionDisplay extends StatelessWidget {
  const SessionDisplay({
    super.key,
    required this.controller,
    this.digitsHeight = 140,
  });

  final WorkoutSessionController controller;

  /// Height of the clock digits; they also shrink to fit the width.
  final double digitsHeight;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = controller.state;

    if (state.isCountingDown) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.getReady.toUpperCase(), style: Chalk.label),
          const SizedBox(height: 4),
          _BigDigits(
            '${state.countdownRemaining}',
            color: Chalk.accent,
            height: digitsHeight,
          ),
        ],
      );
    }

    final config = controller.configuration;
    final snapshot = controller.snapshot;
    final status = controller.status;
    final finished = status == SessionStatus.finished;
    final isRest = snapshot?.phase == WorkoutTimerPhase.rest;
    final progress = finished
        ? 1.0
        : config == null || snapshot == null
        ? 0.0
        : config.hasRounds
        ? snapshot.phaseProgress
        : snapshot.totalProgress;

    String label() {
      if (finished) return l10n.complete;
      if (status == SessionStatus.paused) return l10n.paused;
      if (config == null) return l10n.elapsed;
      if (config.hasRounds) {
        final round =
            '${l10n.round} ${snapshot!.currentRound}/${config.roundCount}';
        if (config.hasRest) {
          return '${isRest ? l10n.rest : l10n.work} · $round';
        }
        return '${l10n.nextStartLabel} · $round';
      }
      return config.countsUp ? l10n.elapsed : l10n.remaining;
    }

    final elapsed = formatSeconds(controller.elapsedSeconds);
    final String detailLeft;
    final String? detailRight;
    if (config == null) {
      detailLeft = '';
      detailRight = null;
    } else if (config.countsUp) {
      detailLeft = l10n.capLabel(formatSeconds(config.workSeconds));
      detailRight = snapshot == null
          ? null
          : '${formatSeconds(snapshot.totalRemaining)} '
                '${l10n.remainingLowercase}';
    } else {
      detailLeft = '$elapsed ${l10n.elapsedLowercase}';
      detailRight = snapshot == null || !config.hasRounds
          ? null
          : '${formatSeconds(snapshot.totalRemaining)} '
                '${l10n.remainingLowercase}';
    }

    final labelColor = isRest && !finished ? Chalk.accentText : Chalk.muted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label().toUpperCase(),
          style: Chalk.label.copyWith(color: labelColor),
        ),
        const SizedBox(height: 4),
        _BigDigits(
          formatSeconds(controller.displaySeconds),
          height: digitsHeight,
        ),
        const SizedBox(height: 16),
        ClipRect(
          child: LinearProgressIndicator(
            value: progress.clamp(0.0, 1.0),
            minHeight: 6,
            color: Chalk.accent,
            backgroundColor: Chalk.track,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: Text(detailLeft, style: Chalk.caption)),
            if (detailRight != null) Text(detailRight, style: Chalk.caption),
          ],
        ),
      ],
    );
  }
}

class _BigDigits extends StatelessWidget {
  const _BigDigits(this.text, {this.color = Chalk.ink, this.height = 140});

  final String text;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomLeft,
        child: Text(
          text,
          maxLines: 1,
          // Drawn large and scaled down, so it stays sharp at any height.
          style: Chalk.numerals(
            height * 1.07,
            color: color,
          ).copyWith(letterSpacing: -1),
        ),
      ),
    );
  }
}

/// AMRAP round counter and For Time finish button.
///
/// [compact] is the version drawn over the camera preview.
class ScoreControls extends StatelessWidget {
  const ScoreControls({
    super.key,
    required this.controller,
    this.compact = false,
  });

  final WorkoutSessionController controller;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final config = controller.configuration;
    final running =
        controller.status == SessionStatus.running ||
        controller.status == SessionStatus.paused;
    if (config == null) return const SizedBox.shrink();

    if (compact) return _compact(l10n, config, running);

    if (config.type == WorkoutTimerType.amrap) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 2, child: ColoredBox(color: Chalk.ink)),
          const SizedBox(height: 14),
          Text(l10n.rounds.toUpperCase(), style: Chalk.label),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${controller.roundsCompleted}',
                  style: Chalk.numerals(88),
                ),
              ),
              IconButton(
                tooltip: l10n.removeRound,
                onPressed: controller.roundsCompleted > 0
                    ? controller.removeRound
                    : null,
                icon: const Icon(Icons.remove_rounded),
                style: IconButton.styleFrom(
                  fixedSize: const Size(56, 56),
                  side: const BorderSide(color: Chalk.line),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _BigButton(
            label: '+ ${l10n.round}',
            onPressed: running ? controller.addRound : null,
          ),
        ],
      );
    }

    if (config.type == WorkoutTimerType.forTime && running) {
      return _BigButton(
        label: l10n.finishWorkout,
        icon: Icons.flag_rounded,
        onPressed: controller.finish,
      );
    }
    return const SizedBox.shrink();
  }

  Widget _compact(
    AppLocalizations l10n,
    WorkoutTimerConfiguration config,
    bool running,
  ) {
    final accent = FilledButton.styleFrom(
      backgroundColor: Chalk.accent,
      foregroundColor: Chalk.paper,
      minimumSize: const Size(0, 52),
    );
    if (config.type == WorkoutTimerType.amrap) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.filled(
            tooltip: l10n.removeRound,
            onPressed: controller.roundsCompleted > 0
                ? controller.removeRound
                : null,
            style: IconButton.styleFrom(
              backgroundColor: Colors.black.withValues(alpha: 0.55),
              foregroundColor: Chalk.paper,
            ),
            icon: const Icon(Icons.remove_rounded),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: accent,
            onPressed: running ? controller.addRound : null,
            icon: const Icon(Icons.add_rounded),
            label: Text(l10n.roundCounter(controller.roundsCompleted)),
          ),
        ],
      );
    }
    if (config.type == WorkoutTimerType.forTime && running) {
      return FilledButton.icon(
        style: accent,
        onPressed: controller.finish,
        icon: const Icon(Icons.flag_rounded),
        label: Text(l10n.finishWorkout),
      );
    }
    return const SizedBox.shrink();
  }
}

/// The large ink action used while working out, easy to hit mid-set.
class _BigButton extends StatelessWidget {
  const _BigButton({required this.label, required this.onPressed, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label.toUpperCase(),
      style: const TextStyle(
        fontFamily: Chalk.display,
        fontWeight: FontWeight.w800,
        fontSize: 30,
        letterSpacing: 1,
      ),
    );
    final style = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(72),
    );
    final icon = this.icon;
    return icon == null
        ? FilledButton(style: style, onPressed: onPressed, child: text)
        : FilledButton.icon(
            style: style,
            onPressed: onPressed,
            icon: Icon(icon, size: 26),
            label: text,
          );
  }
}
