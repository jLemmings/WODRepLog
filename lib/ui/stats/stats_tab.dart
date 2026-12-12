import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../domain/lift_stats.dart';
import '../../domain/strength_tools.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../common/widgets.dart';
import 'lift_chart.dart';
import 'lift_entry_sheet.dart';
import 'strength_tools_screen.dart';

enum StatsRange { all, year, sixMonths, threeMonths }

class StatsTab extends StatefulWidget {
  const StatsTab({super.key});

  @override
  State<StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<StatsTab> {
  String? _selectedLift;
  StatsRange _range = StatsRange.all;

  DateTime? get _since {
    final now = DateTime.now();
    return switch (_range) {
      StatsRange.all => null,
      StatsRange.year => DateTime(now.year - 1, now.month, now.day),
      StatsRange.sixMonths => DateTime(now.year, now.month - 6, now.day),
      StatsRange.threeMonths => DateTime(now.year, now.month - 3, now.day),
    };
  }

  Future<void> _openSheet({LiftEntry? existing}) async {
    final deps = AppScope.of(context);
    final result = await showLiftEntrySheet(
      context,
      unit: deps.settings.weightUnit,
      initialLiftName: _selectedLift ?? '',
      existing: existing,
    );
    switch (result) {
      case LiftSaved(:final entry):
        await deps.lifts.save(entry);
        if (mounted) setState(() => _selectedLift = entry.liftName);
      case LiftDeleted(:final id):
        if (!mounted) return;
        final l10n = AppLocalizations.of(context);
        if (await confirmDelete(context, l10n.deleteLiftConfirm)) {
          await deps.lifts.delete(id);
        }
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([deps.lifts, deps.settings]),
      builder: (context, _) => FutureBuilder<List<LiftEntry>>(
        future: deps.lifts.all(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return _buildContent(
            context,
            LiftStats(entries: snapshot.data!),
            deps.settings.weightUnit,
          );
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, LiftStats stats, WeightUnit unit) {
    final l10n = AppLocalizations.of(context);
    final names = stats.liftNames;
    final selected = names.contains(_selectedLift)
        ? _selectedLift
        : names.firstOrNull;

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        PageTitle(
          l10n.liftProgress,
          trailing: IconButton.filled(
            onPressed: _openSheet,
            icon: const Icon(Icons.add_rounded),
            tooltip: l10n.addLift,
            style: IconButton.styleFrom(
              backgroundColor: Chalk.ink,
              foregroundColor: Chalk.paper,
              fixedSize: const Size(48, 48),
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (selected == null)
          EmptyState(
            icon: Icons.fitness_center_rounded,
            message: l10n.noLiftsYet,
            action: FilledButton.icon(
              onPressed: _openSheet,
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.addLift),
            ),
          )
        else ...[
          _LiftSelector(
            liftNames: names,
            selectedLift: selected,
            onSelected: (lift) => setState(() => _selectedLift = lift),
          ),
          const SizedBox(height: 28),
          _PrBlock(
            best: stats.bestEntryFor(selected),
            unit: unit,
            onTools: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => StrengthToolsScreen(
                  liftName: selected,
                  entries: stats.entriesFor(selected),
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),
          PanelTitle(l10n.estimatedOneRepMaxTrend),
          const SizedBox(height: 10),
          _RangeChips(
            value: _range,
            onChanged: (range) => setState(() => _range = range),
          ),
          const SizedBox(height: 12),
          Panel(
            child: LiftChart(
              entries: stats.entriesFor(selected, since: _since),
              unit: unit,
              color: Chalk.accent,
              emptyMessage: l10n.needTwoEntries,
            ),
          ),
          const SizedBox(height: 28),
          _LiftHistory(
            entries: stats
                .entriesFor(selected, since: _since)
                .reversed
                .toList(),
            isNewPr: stats.isNewPr,
            unit: unit,
            onTap: (entry) => _openSheet(existing: entry),
          ),
        ],
      ],
    );
  }
}

class _RangeChips extends StatelessWidget {
  const _RangeChips({required this.value, required this.onChanged});

  final StatsRange value;
  final ValueChanged<StatsRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = {
      StatsRange.all: l10n.rangeAll,
      StatsRange.year: l10n.rangeYear,
      StatsRange.sixMonths: l10n.rangeSixMonths,
      StatsRange.threeMonths: l10n.rangeThreeMonths,
    };
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in labels.entries)
          ChoiceChip(
            label: Text(entry.value),
            selected: entry.key == value,
            onSelected: (_) => onChanged(entry.key),
            labelStyle: TextStyle(
              fontWeight: FontWeight.w600,
              color: entry.key == value ? Chalk.paper : Chalk.ink,
            ),
            side: BorderSide(
              color: entry.key == value ? Chalk.ink : Chalk.line,
            ),
          ),
      ],
    );
  }
}

class _LiftSelector extends StatefulWidget {
  const _LiftSelector({
    required this.liftNames,
    required this.selectedLift,
    required this.onSelected,
  });

  final List<String> liftNames;
  final String selectedLift;
  final ValueChanged<String> onSelected;

  @override
  State<_LiftSelector> createState() => _LiftSelectorState();
}

class _LiftSelectorState extends State<_LiftSelector> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = _search.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? widget.liftNames
        : widget.liftNames
              .where((lift) => lift.toLowerCase().contains(query))
              .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('lift-search-field'),
          controller: _search,
          textInputAction: TextInputAction.search,
          decoration: appInputDecoration(
            label: l10n.searchLifts,
            suffix: _search.text.isEmpty
                ? const Icon(Icons.search_rounded)
                : IconButton(
                    onPressed: () => setState(_search.clear),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: l10n.clearSearch,
                  ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(l10n.noMatchingLifts, style: Chalk.caption),
          )
        else
          SizedBox(
            height: math.min(208, filtered.length * 52.0),
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final lift = filtered[index];
                final isSelected = lift == widget.selectedLift;
                return LogRow(
                  minHeight: 52,
                  onTap: () {
                    widget.onSelected(lift);
                    FocusScope.of(context).unfocus();
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          lift,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected ? Chalk.ink : Chalk.muted,
                          ),
                        ),
                      ),
                      if (isSelected)
                        const Icon(Icons.check_rounded, color: Chalk.accent),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _PrBlock extends StatelessWidget {
  const _PrBlock({
    required this.best,
    required this.unit,
    required this.onTools,
  });

  final LiftEntry? best;
  final WeightUnit unit;
  final VoidCallback onTools;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entry = best;
    if (entry == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const InkRule(),
        const SizedBox(height: 14),
        Text(l10n.currentPr.toUpperCase(), style: Chalk.label),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            l10n.weightTimesReps(
              formatWeight(unit.fromKg(entry.weight)),
              unit.symbol,
              entry.reps,
            ),
            style: Chalk.numerals(72),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.estimatedOneRepMaxValue(
            formatWeight(unit.fromKg(entry.estimatedOneRepMax)),
            unit.symbol,
          ),
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Chalk.accentText,
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: onTools,
          icon: const Icon(Icons.calculate_outlined),
          label: Text(l10n.strengthTools),
        ),
      ],
    );
  }
}

class _LiftHistory extends StatelessWidget {
  const _LiftHistory({
    required this.entries,
    required this.isNewPr,
    required this.unit,
    required this.onTap,
  });

  final List<LiftEntry> entries;
  final bool Function(LiftEntry entry) isNewPr;
  final WeightUnit unit;
  final ValueChanged<LiftEntry> onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelTitle(l10n.liftHistory),
        const SizedBox(height: 8),
        const InkRule(),
        for (final entry in entries)
          LogRow(
            minHeight: 64,
            onTap: () => onTap(entry),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.repsAtWeight(
                          entry.reps,
                          formatWeight(unit.fromKg(entry.weight)),
                          unit.symbol,
                        ),
                        style: Chalk.numerals(26),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          formatDate(context, entry.performedAt),
                          if (entry.notes.isNotEmpty) entry.notes,
                        ].join(' · '),
                        style: Chalk.caption.copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                ),
                if (isNewPr(entry))
                  AccentTag(l10n.newPr)
                else
                  const Icon(Icons.edit_outlined, size: 18, color: Chalk.muted),
              ],
            ),
          ),
      ],
    );
  }
}
