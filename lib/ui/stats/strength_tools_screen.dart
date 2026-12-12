import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../domain/lift_stats.dart';
import '../../domain/strength_tools.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../common/widgets.dart';

/// Percentages of the estimated 1RM, best weight per rep count, and a plate
/// calculator for one lift.
class StrengthToolsScreen extends StatefulWidget {
  const StrengthToolsScreen({
    super.key,
    required this.liftName,
    required this.entries,
  });

  final String liftName;
  final List<LiftEntry> entries;

  @override
  State<StrengthToolsScreen> createState() => _StrengthToolsScreenState();
}

class _StrengthToolsScreenState extends State<StrengthToolsScreen> {
  final _target = TextEditingController();
  double? _bar;

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final unit = AppScope.of(context).settings.weightUnit;
    final stats = LiftStats(entries: widget.entries);
    final best = stats.bestEntryFor(widget.liftName);
    final oneRepMax = best == null ? 0.0 : unit.fromKg(best.estimatedOneRepMax);
    const accent = Chalk.accentText;
    final bar = _bar ?? unit.barWeights.first;

    return Scaffold(
      appBar: AppBar(title: Text(widget.liftName.toUpperCase())),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PanelTitle(
                    l10n.percentagesOf(formatWeight(oneRepMax), unit.symbol),
                  ),
                  const SizedBox(height: 8),
                  for (final row in percentageTable(oneRepMax, unit))
                    _TableRow(
                      left: '${row.percent} %',
                      right: '${formatWeight(row.weight)} ${unit.symbol}',
                      highlight: row.percent == 100,
                      color: accent,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PanelTitle(l10n.repMaxes),
                  const SizedBox(height: 8),
                  for (final repMax in repMaxTable(widget.entries))
                    _TableRow(
                      left: l10n.repMaxLabel(repMax.reps),
                      right:
                          '${formatWeight(unit.fromKg(repMax.entry.weight))} '
                          '${unit.symbol} · '
                          '${formatDate(context, repMax.entry.performedAt)}',
                      color: accent,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PanelTitle(l10n.plateCalculator),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _target,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: appInputDecoration(
                            label: l10n.targetWeight(unit.symbol),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 12),
                      DropdownButton<double>(
                        value: bar,
                        dropdownColor: Chalk.paper,
                        items: [
                          for (final weight in unit.barWeights)
                            DropdownMenuItem(
                              value: weight,
                              child: Text(
                                l10n.barWeight(
                                  formatWeight(weight),
                                  unit.symbol,
                                ),
                              ),
                            ),
                        ],
                        onChanged: (value) => setState(() => _bar = value),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _PlateResult(
                    target: double.tryParse(_target.text.replaceAll(',', '.')),
                    bar: bar,
                    unit: unit,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TableRow extends StatelessWidget {
  const _TableRow({
    required this.left,
    required this.right,
    required this.color,
    this.highlight = false,
  });

  final String left;
  final String right;
  final Color color;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            left,
            style: TextStyle(
              color: highlight ? color : Chalk.muted,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 12),
          // Weight and date can be long (pounds, German dates): wrap rather
          // than overflow on narrow phones.
          Expanded(
            child: Text(
              right,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: highlight ? color : Chalk.ink,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlateResult extends StatelessWidget {
  const _PlateResult({
    required this.target,
    required this.bar,
    required this.unit,
  });

  final double? target;
  final double bar;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const style = Chalk.caption;
    final value = target;
    if (value == null || value <= 0) {
      return Text(l10n.plateCalculatorHint, style: style);
    }
    if (value < bar) return Text(l10n.targetBelowBar, style: style);

    final load = plateLoad(target: value, bar: bar, plates: unit.plateSizes);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          load.platesPerSide.isEmpty
              ? l10n.emptyBar
              : l10n.platesPerSide(
                  load.platesPerSide.map(formatWeight).join(' + '),
                ),
          style: const TextStyle(
            color: Chalk.ink,
            fontWeight: FontWeight.w900,
            fontSize: 16,
          ),
        ),
        if (load.remainder.abs() > 1e-6) ...[
          const SizedBox(height: 4),
          Text(
            l10n.closestLoad(formatWeight(load.loadedWeight), unit.symbol),
            style: style,
          ),
        ],
      ],
    );
  }
}
