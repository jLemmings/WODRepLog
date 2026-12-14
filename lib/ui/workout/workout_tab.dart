import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../domain/workout_models.dart';
import '../../domain/workout_timer.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../barpath/bar_path_screen.dart';
import '../common/widgets.dart';
import 'workout_labels.dart';
import 'workout_setup_screen.dart';

class WorkoutTab extends StatelessWidget {
  const WorkoutTab({super.key});

  static const _defaults = {
    WorkoutTimerType.amrap: WorkoutTimerConfiguration(
      type: WorkoutTimerType.amrap,
      workSeconds: 600,
    ),
    WorkoutTimerType.emom: WorkoutTimerConfiguration(
      type: WorkoutTimerType.emom,
      workSeconds: 60,
      rounds: 10,
    ),
    WorkoutTimerType.forTime: WorkoutTimerConfiguration(
      type: WorkoutTimerType.forTime,
      workSeconds: 900,
    ),
    WorkoutTimerType.tabata: WorkoutTimerConfiguration(
      type: WorkoutTimerType.tabata,
      workSeconds: 20,
      restSeconds: 10,
      rounds: 8,
    ),
  };

  static const _order = [
    WorkoutTimerType.amrap,
    WorkoutTimerType.emom,
    WorkoutTimerType.forTime,
    WorkoutTimerType.tabata,
  ];

  void _open(
    BuildContext context,
    WorkoutTimerConfiguration config, {
    String name = '',
    WorkoutPreset? preset,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => WorkoutSetupScreen(
          initialConfiguration: config,
          initialName: name,
          preset: preset,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final workouts = AppScope.of(context).workouts;

    return ListenableBuilder(
      listenable: workouts,
      builder: (context, _) =>
          FutureBuilder<(List<WorkoutPreset>, List<WorkoutResult>)>(
            future: Future.wait([workouts.presets(), workouts.results()]).then(
              (values) => (
                values[0] as List<WorkoutPreset>,
                values[1] as List<WorkoutResult>,
              ),
            ),
            builder: (context, snapshot) {
              final presets = snapshot.data?.$1 ?? const <WorkoutPreset>[];
              final results = snapshot.data?.$2 ?? const <WorkoutResult>[];
              return ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                children: [
                  PageTitle(
                    l10n.chooseFormatTitle,
                    subtitle: l10n.chooseFormatSubtitle,
                  ),
                  const SizedBox(height: 20),
                  const InkRule(),
                  for (final type in _order)
                    _FormatRow(
                      title: timerTypeTitle(l10n, type),
                      description: timerTypeDescription(l10n, type),
                      summary: describeConfiguration(l10n, _defaults[type]!),
                      onTap: () => _open(context, _defaults[type]!),
                    ),
                  _BarPathRow(
                    title: l10n.barPathTitle,
                    description: l10n.barPathDescription,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => const BarPathScreen(),
                      ),
                    ),
                  ),
                  if (presets.isNotEmpty) ...[
                    const SizedBox(height: 32),
                    PanelTitle(l10n.myWorkouts),
                    const SizedBox(height: 8),
                    const InkRule(),
                    for (final preset in presets)
                      _PresetRow(
                        preset: preset,
                        onTap: () => _open(
                          context,
                          preset.configuration,
                          name: preset.name,
                          preset: preset,
                        ),
                        onDelete: () async {
                          if (await confirmDelete(
                            context,
                            l10n.deletePresetConfirm(preset.name),
                          )) {
                            await workouts.deletePreset(preset.id);
                          }
                        },
                      ),
                  ],
                  const SizedBox(height: 32),
                  PanelTitle(l10n.benchmarks),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 148,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: benchmarkWorkouts.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final preset = benchmarkWorkouts[index];
                        return _BenchmarkCard(
                          preset: preset,
                          best: bestResultFor(preset, results),
                          onTap: () => _open(
                            context,
                            preset.configuration,
                            name: preset.name,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }
}

/// The best scored result logged for [preset], if any.
WorkoutResult? bestResultFor(WorkoutPreset preset, List<WorkoutResult> all) {
  final same = all
      .where(
        (result) =>
            result.name.toLowerCase() == preset.name.toLowerCase() &&
            result.configuration == preset.configuration,
      )
      .toList();
  for (final result in same) {
    if (same.length == 1) {
      return _isScored(result) ? result : null;
    }
    if (isBestResult(result, same)) return result;
  }
  return null;
}

bool _isScored(WorkoutResult result) => switch (result.type) {
  WorkoutTimerType.forTime => result.finishSeconds != null,
  WorkoutTimerType.amrap => result.rounds != null,
  _ => false,
};

class _FormatRow extends StatelessWidget {
  const _FormatRow({
    required this.title,
    required this.description,
    required this.summary,
    required this.onTap,
  });

  final String title;
  final String description;
  final String summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LogRow(
      onTap: onTap,
      minHeight: 80,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title.toUpperCase(), style: Chalk.headline(34)),
                const SizedBox(height: 4),
                Text(description, style: Chalk.caption),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              summary,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Chalk.numerals(
                22,
                color: Chalk.muted,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 10),
          const Icon(Icons.arrow_forward_rounded, color: Chalk.accent),
        ],
      ),
    );
  }
}

/// Opens the bar path camera; styled like the timer formats above it.
class _BarPathRow extends StatelessWidget {
  const _BarPathRow({
    required this.title,
    required this.description,
    required this.onTap,
  });

  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LogRow(
      onTap: onTap,
      minHeight: 80,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title.toUpperCase(), style: Chalk.headline(34)),
                const SizedBox(height: 4),
                Text(description, style: Chalk.caption),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const Icon(Icons.timeline_rounded, color: Chalk.muted),
          const SizedBox(width: 10),
          const Icon(Icons.arrow_forward_rounded, color: Chalk.accent),
        ],
      ),
    );
  }
}

class _PresetRow extends StatelessWidget {
  const _PresetRow({
    required this.preset,
    required this.onTap,
    required this.onDelete,
  });

  final WorkoutPreset preset;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final config = preset.configuration;
    return LogRow(
      onTap: onTap,
      minHeight: 64,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  preset.name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${timerTypeTitle(l10n, config.type)} · '
                  '${describeConfiguration(l10n, config)}',
                  style: Chalk.caption,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.delete,
            icon: const Icon(Icons.delete_outline_rounded, color: Chalk.muted),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _BenchmarkCard extends StatelessWidget {
  const _BenchmarkCard({
    required this.preset,
    required this.best,
    required this.onTap,
  });

  final WorkoutPreset preset;
  final WorkoutResult? best;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final config = preset.configuration;
    final best = this.best;
    return SizedBox(
      width: 150,
      child: Panel(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  preset.name.toUpperCase(),
                  style: Chalk.headline(24),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  '${timerTypeTitle(l10n, config.type)} · '
                  '${describeConfiguration(l10n, config)}',
                  style: Chalk.caption.copyWith(fontSize: 13),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const Spacer(),
                if (best != null)
                  Text(
                    l10n.bestWithScore(describeScore(l10n, best)),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Chalk.accentText,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                else
                  Text(
                    l10n.notDoneYet,
                    style: Chalk.caption.copyWith(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
