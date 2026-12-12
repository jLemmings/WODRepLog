import 'dart:math' as math;

import 'lift_stats.dart';

enum WeightUnit {
  kg,
  lb;

  static const double poundsPerKilogram = 2.2046226218;

  String get symbol => name;

  double fromKg(double kg) =>
      this == WeightUnit.kg ? kg : kg * poundsPerKilogram;
  double toKg(double value) =>
      this == WeightUnit.kg ? value : value / poundsPerKilogram;

  /// Smallest load increment that is practical to put on a bar.
  double get loadingStep => this == WeightUnit.kg ? 0.5 : 1;

  /// Standard bar weights, heaviest first.
  List<double> get barWeights =>
      this == WeightUnit.kg ? [20, 15, 10] : [45, 35, 15];

  /// Standard plate sizes, heaviest first.
  List<double> get plateSizes => this == WeightUnit.kg
      ? [25, 20, 15, 10, 5, 2.5, 1.25, 0.5]
      : [55, 45, 35, 25, 10, 5, 2.5];

  static WeightUnit parse(String? value) =>
      WeightUnit.values.where((unit) => unit.name == value).firstOrNull ??
      WeightUnit.kg;
}

double roundTo(double value, double step) => (value / step).round() * step;

String formatWeight(double value) {
  final rounded = (value * 100).round() / 100;
  if (rounded % 1 == 0) return rounded.toInt().toString();
  return rounded
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

class PercentageRow {
  const PercentageRow(this.percent, this.weight);

  final int percent;

  /// In the display unit, rounded to a loadable weight.
  final double weight;
}

/// Training weights from 50% to 100% of [oneRepMax] (display unit).
List<PercentageRow> percentageTable(double oneRepMax, WeightUnit unit) {
  return [
    for (var percent = 100; percent >= 50; percent -= 5)
      PercentageRow(
        percent,
        roundTo(oneRepMax * percent / 100, unit.loadingStep),
      ),
  ];
}

class RepMax {
  const RepMax(this.reps, this.entry);

  final int reps;
  final LiftEntry entry;
}

/// Heaviest set logged for each rep count from 1 to [maxReps]. Doing more reps
/// at a weight also counts for fewer reps.
List<RepMax> repMaxTable(List<LiftEntry> entries, {int maxReps = 10}) {
  final result = <RepMax>[];
  for (var reps = 1; reps <= maxReps; reps++) {
    LiftEntry? best;
    for (final entry in entries) {
      if (entry.reps < reps) continue;
      if (best == null || entry.weight > best.weight) best = entry;
    }
    if (best != null) result.add(RepMax(reps, best));
  }
  return result;
}

class PlateLoad {
  const PlateLoad({
    required this.platesPerSide,
    required this.loadedWeight,
    required this.remainder,
  });

  /// Plates for one side, heaviest first.
  final List<double> platesPerSide;

  /// Bar plus plates.
  final double loadedWeight;

  /// Target minus [loadedWeight]; non-zero when the plates cannot match.
  final double remainder;
}

/// Greedy plate breakdown for [target] on a [bar] (all in the same unit).
PlateLoad plateLoad({
  required double target,
  required double bar,
  required List<double> plates,
}) {
  var perSide = math.max((target - bar) / 2, 0.0);
  final result = <double>[];
  for (final plate in plates) {
    while (perSide + 1e-9 >= plate) {
      result.add(plate);
      perSide -= plate;
    }
  }
  final loaded = bar + result.fold<double>(0, (sum, plate) => sum + plate) * 2;
  return PlateLoad(
    platesPerSide: result,
    loadedWeight: loaded,
    remainder: target - loaded,
  );
}
