import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../domain/qualifiers.dart';
import '../../domain/strength_tools.dart';
import '../../domain/workout_timer.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../common/widgets.dart';
import 'qualifier_entry_sheet.dart';
import 'qualifier_labels.dart';
import 'qualifier_session.dart';

/// Open and qualifier attempts, grouped by event, then by workout.
class QualifiersTab extends StatefulWidget {
  const QualifiersTab({super.key});

  @override
  State<QualifiersTab> createState() => _QualifiersTabState();
}

class _QualifiersTabState extends State<QualifiersTab> {
  /// Attempts swiped away whose delete is still running. A dismissed row
  /// must leave the list at once, before the database answers.
  final _dismissed = <String>{};

  Future<void> _delete(String id) async {
    setState(() => _dismissed.add(id));
    await AppScope.of(context).qualifiers.delete(id);
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([deps.qualifiers, deps.settings]),
      builder: (context, _) => FutureBuilder<List<QualifierEntry>>(
        future: deps.qualifiers.all(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return _QualifierList(
            entries: snapshot.data!
                .where((entry) => !_dismissed.contains(entry.id))
                .toList(),
            unit: deps.settings.weightUnit,
            onDelete: _delete,
          );
        },
      ),
    );
  }
}

/// Opens the sheet and applies the result. [entries] supplies the event
/// suggestions.
Future<void> editQualifier(
  BuildContext context, {
  required List<QualifierEntry> entries,
  QualifierEntry? existing,
  QualifierEntry? initial,
}) async {
  final deps = AppScope.of(context);
  final l10n = AppLocalizations.of(context);
  final result = await showQualifierEntrySheet(
    context,
    unit: deps.settings.weightUnit,
    knownEvents: {for (final entry in entries) entry.event}.toList(),
    existing: existing,
    initial: initial,
  );
  switch (result) {
    case QualifierSaved(:final entry):
      await deps.qualifiers.save(entry);
    case QualifierDeleted(:final entry):
      if (!context.mounted) return;
      if (await confirmDelete(
        context,
        l10n.deleteQualifierConfirm(entry.workout),
      )) {
        await deps.qualifiers.delete(entry.id);
      }
    case null:
      break;
  }
}

class _QualifierList extends StatelessWidget {
  const _QualifierList({
    required this.entries,
    required this.unit,
    required this.onDelete,
  });

  /// Newest first.
  final List<QualifierEntry> entries;
  final WeightUnit unit;
  final Future<void> Function(String id) onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final best = bestQualifierAttempts(entries);
    // Recording a new workout starts in the most recent event.
    final newTemplate = QualifierEntry(
      id: '',
      event: entries.firstOrNull?.event ?? '',
      workout: '',
      division: entries.firstOrNull?.division ?? QualifierDivision.rx,
      scoreType: QualifierScoreType.time,
      performedAt: DateTime.now(),
    );

    // Events in order of their newest attempt; workouts in name order.
    final events = <String, Map<String, List<QualifierEntry>>>{};
    for (final entry in entries) {
      events
          .putIfAbsent(entry.event, () => {})
          .putIfAbsent(entry.workout, () => [])
          .add(entry);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        PageTitle(
          l10n.qualifiersTitle,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleIconButton(
                icon: Icons.videocam_outlined,
                tooltip: l10n.recordAttempt,
                onPressed: () => openQualifierRecording(context, newTemplate),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: () => editQualifier(context, entries: entries),
                icon: const Icon(Icons.add_rounded),
                tooltip: l10n.addQualifier,
                style: IconButton.styleFrom(
                  backgroundColor: Chalk.ink,
                  foregroundColor: Chalk.paper,
                  fixedSize: const Size(48, 48),
                ),
              ),
            ],
          ),
        ),
        if (entries.isEmpty)
          EmptyState(
            icon: Icons.emoji_events_outlined,
            message: l10n.noQualifiersYet,
            action: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: () => editQualifier(context, entries: entries),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.addQualifier),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => openQualifierRecording(context, newTemplate),
                  icon: const Icon(Icons.videocam_outlined),
                  label: Text(l10n.recordAttempt),
                ),
              ],
            ),
          )
        else ...[
          const SizedBox(height: 8),
          Text(l10n.qualifiersSubtitle, style: Chalk.caption),
          for (final MapEntry(key: event, value: workouts)
              in events.entries) ...[
            const SizedBox(height: 28),
            Text(event.toUpperCase(), style: Chalk.label),
            const SizedBox(height: 8),
            const InkRule(),
            for (final name in workouts.keys.toList()..sort(_naturalCompare))
              _WorkoutGroup(
                attempts: workouts[name]!,
                best: best,
                unit: unit,
                allEntries: entries,
                onDelete: onDelete,
              ),
          ],
        ],
      ],
    );
  }
}

/// "26.2" before "26.10".
int _naturalCompare(String a, String b) {
  final pattern = RegExp(r'\d+|\D+');
  final x = pattern.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
  final y = pattern.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
  for (var i = 0; i < x.length && i < y.length; i++) {
    final nx = int.tryParse(x[i]), ny = int.tryParse(y[i]);
    final result = nx != null && ny != null
        ? nx.compareTo(ny)
        : x[i].compareTo(y[i]);
    if (result != 0) return result;
  }
  return x.length.compareTo(y.length);
}

class _WorkoutGroup extends StatelessWidget {
  const _WorkoutGroup({
    required this.attempts,
    required this.best,
    required this.unit,
    required this.allEntries,
    required this.onDelete,
  });

  /// Newest first.
  final List<QualifierEntry> attempts;
  final Set<String> best;
  final WeightUnit unit;
  final List<QualifierEntry> allEntries;
  final Future<void> Function(String id) onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final latest = attempts.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  latest.workout.toUpperCase(),
                  style: Chalk.headline(30),
                ),
              ),
              CircleIconButton(
                icon: Icons.videocam_outlined,
                tooltip: l10n.recordAttempt,
                onPressed: () =>
                    openQualifierRecording(context, latest.asTemplate()),
              ),
              const SizedBox(width: 8),
              CircleIconButton(
                icon: Icons.add_rounded,
                tooltip: l10n.addQualifier,
                onPressed: () => editQualifier(
                  context,
                  entries: allEntries,
                  initial: latest.asTemplate(),
                ),
              ),
            ],
          ),
        ),
        for (final attempt in attempts)
          _AttemptRow(
            entry: attempt,
            isBest: best.contains(attempt.id),
            unit: unit,
            allEntries: allEntries,
            onDelete: () => onDelete(attempt.id),
          ),
      ],
    );
  }
}

class _AttemptRow extends StatelessWidget {
  const _AttemptRow({
    required this.entry,
    required this.isBest,
    required this.unit,
    required this.allEntries,
    required this.onDelete,
  });

  final QualifierEntry entry;
  final bool isBest;
  final WeightUnit unit;
  final List<QualifierEntry> allEntries;
  final Future<void> Function() onDelete;

  Future<bool> _confirmDelete(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return confirmDelete(context, l10n.deleteQualifierConfirm(entry.workout));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final details = [
      divisionLabel(l10n, entry.division),
      if (entry.tiebreakSeconds != null)
        l10n.tiebreakValue(formatSeconds(entry.tiebreakSeconds!)),
    ].join(' · ');
    final caption = [
      if (entry.videoSaved) l10n.videoRecorded,
      if (entry.notes.isNotEmpty) entry.notes,
    ].join(' · ');

    return Dismissible(
      key: ValueKey(entry.id),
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
        onTap: () =>
            editQualifier(context, entries: allEntries, existing: entry),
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
                    DateFormat('dd', locale).format(entry.performedAt),
                    style: Chalk.numerals(24),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat.MMM(locale)
                        .format(entry.performedAt)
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
                    details,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (caption.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      caption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Chalk.caption.copyWith(fontSize: 13),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  qualifierScore(l10n, entry, unit),
                  style: Chalk.numerals(26),
                ),
                if (entry.submitted || isBest) ...[
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isBest) AccentTag(l10n.bestScore),
                      if (isBest && entry.submitted) const SizedBox(width: 8),
                      if (entry.submitted) _InkTag(l10n.submitted),
                    ],
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Like [AccentTag], in ink: used for the "submitted" state.
class _InkTag extends StatelessWidget {
  const _InkTag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      color: Chalk.ink,
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontFamily: Chalk.body,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
          color: Chalk.paper,
        ),
      ),
    );
  }
}
