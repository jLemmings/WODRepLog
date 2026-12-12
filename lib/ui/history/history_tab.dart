import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../domain/workout_models.dart';
import '../../domain/workout_timer.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../common/widgets.dart';
import '../workout/result_sheet.dart';
import '../workout/workout_labels.dart';

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  /// Null shows every format.
  WorkoutTimerType? _filter;

  /// Results swiped away whose delete is still running. A dismissed row must
  /// leave the list at once, before the database answers.
  final _dismissed = <String>{};

  Future<void> _delete(String id) async {
    setState(() => _dismissed.add(id));
    await AppScope.of(context).workouts.deleteResult(id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final workouts = AppScope.of(context).workouts;
    final locale = Localizations.localeOf(context).toLanguageTag();

    return ListenableBuilder(
      listenable: workouts,
      builder: (context, _) => FutureBuilder<List<WorkoutResult>>(
        future: workouts.results(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final all = snapshot.data!
              .where((result) => !_dismissed.contains(result.id))
              .toList();
          final shown = _filter == null
              ? all
              : all.where((result) => result.type == _filter).toList();

          final children = <Widget>[];
          String? month;
          for (final result in shown) {
            final label = DateFormat.yMMMM(locale).format(result.performedAt);
            if (label != month) {
              month = label;
              children.add(
                Padding(
                  padding: EdgeInsets.only(top: children.isEmpty ? 0 : 24),
                  child: Text(label.toUpperCase(), style: Chalk.label),
                ),
              );
            }
            children.add(
              _ResultRow(
                result: result,
                best: isBestResult(result, all),
                locale: locale,
                onDelete: () => _delete(result.id),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            children: [
              PageTitle(l10n.historyTitle),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChip(
                      label: l10n.rangeAll,
                      selected: _filter == null,
                      onSelected: () => setState(() => _filter = null),
                    ),
                    for (final type in WorkoutTimerType.values)
                      _FilterChip(
                        label: timerTypeTitle(l10n, type),
                        selected: _filter == type,
                        onSelected: () => setState(() => _filter = type),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (shown.isEmpty)
                EmptyState(
                  icon: Icons.history_edu_rounded,
                  message: l10n.noWorkoutsYet,
                )
              else ...[
                ...children,
                const SizedBox(height: 16),
                Text(l10n.historySubtitle, style: Chalk.caption),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: selected ? Chalk.paper : Chalk.ink,
        ),
        side: BorderSide(color: selected ? Chalk.ink : Chalk.line),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.result,
    required this.best,
    required this.locale,
    required this.onDelete,
  });

  final WorkoutResult result;
  final bool best;
  final String locale;
  final Future<void> Function() onDelete;

  Future<void> _edit(BuildContext context) async {
    final workouts = AppScope.of(context).workouts;
    final edited = await showResultSheet(context, result, isEditing: true);
    if (edited != null) await workouts.saveResult(edited);
  }

  Future<bool> _confirmDelete(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return confirmDelete(context, l10n.deleteResultConfirm(result.name));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final details = [
      '${timerTypeTitle(l10n, result.type)} '
          '${describeConfiguration(l10n, result.configuration)}',
      if (result.videoSaved) l10n.videoRecorded,
    ].join(' · ');

    return Dismissible(
      key: ValueKey(result.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Chalk.accent,
        child: const Icon(Icons.delete_outline_rounded, color: Chalk.paper),
      ),
      child: LogRow(
        onTap: () => _edit(context),
        onLongPress: () async {
          if (await _confirmDelete(context)) await onDelete();
        },
        child: Row(
          children: [
            SizedBox(
              width: 40,
              child: Column(
                children: [
                  Text(
                    DateFormat('dd', locale).format(result.performedAt),
                    style: Chalk.numerals(24),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat.E(locale)
                        .format(result.performedAt)
                        .toUpperCase(),
                    style: Chalk.caption.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(details, style: Chalk.caption.copyWith(fontSize: 13)),
                  if (result.notes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      result.notes,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(compactScore(l10n, result), style: Chalk.numerals(26)),
                if (best) ...[
                  const SizedBox(height: 4),
                  AccentTag(l10n.bestScore),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A short score for the right-hand column, e.g. "6:42", "18 + 10".
String compactScore(AppLocalizations l10n, WorkoutResult result) {
  switch (result.type) {
    case WorkoutTimerType.forTime:
      final finish = result.finishSeconds;
      return finish == null ? l10n.capped : formatSeconds(finish);
    case WorkoutTimerType.amrap:
      final rounds = result.rounds;
      if (rounds == null) return formatSeconds(result.elapsedSeconds);
      return '$rounds + ${result.reps ?? 0}';
    case WorkoutTimerType.emom:
    case WorkoutTimerType.tabata:
      final reps = result.reps;
      return reps == null
          ? formatSeconds(result.elapsedSeconds)
          : l10n.repsCount(reps);
  }
}
