import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/domain/lift_stats.dart';
import 'package:wodreplog/domain/strength_tools.dart';

LiftEntry lift(double weight, int reps) => LiftEntry(
  id: '$weight-$reps',
  liftName: 'Back Squat',
  weight: weight,
  reps: reps,
  performedAt: DateTime(2026, 1, 1),
);

void main() {
  test('unit conversion', () {
    expect(WeightUnit.lb.fromKg(100), closeTo(220.46, 0.01));
    expect(WeightUnit.lb.toKg(WeightUnit.lb.fromKg(80)), closeTo(80, 1e-9));
    expect(WeightUnit.kg.fromKg(80), 80);
    expect(WeightUnit.parse('lb'), WeightUnit.lb);
    expect(WeightUnit.parse(null), WeightUnit.kg);
  });

  test('formatWeight trims trailing zeros', () {
    expect(formatWeight(100), '100');
    expect(formatWeight(102.5), '102.5');
    expect(formatWeight(1.25), '1.25');
    expect(formatWeight(80.004), '80');
  });

  test('percentage table rounds to the loading step', () {
    final rows = percentageTable(101, WeightUnit.kg);
    expect(rows.first.percent, 100);
    expect(rows.first.weight, 101);
    expect(rows.last.percent, 50);
    expect(rows.last.weight, 50.5);
    expect(rows, hasLength(11));
  });

  test('rep max table counts heavier sets for fewer reps', () {
    final table = repMaxTable([
      lift(100, 1),
      lift(90, 3),
      lift(95, 2),
      lift(70, 10),
    ]);
    final byReps = {for (final row in table) row.reps: row.entry.weight};
    expect(byReps[1], 100);
    expect(byReps[2], 95);
    expect(byReps[3], 90);
    expect(byReps[5], 70);
    expect(byReps[10], 70);
  });

  test('plate calculator', () {
    final load = plateLoad(
      target: 102.5,
      bar: 20,
      plates: WeightUnit.kg.plateSizes,
    );
    expect(load.platesPerSide, [25, 15, 1.25]);
    expect(load.loadedWeight, 102.5);
    expect(load.remainder, 0);

    final odd = plateLoad(
      target: 100.3,
      bar: 20,
      plates: WeightUnit.kg.plateSizes,
    );
    expect(odd.loadedWeight, 100);

    final light = plateLoad(
      target: 15,
      bar: 20,
      plates: WeightUnit.kg.plateSizes,
    );
    expect(light.platesPerSide, isEmpty);
  });

  test('e1RM uses the weight itself for singles', () {
    expect(lift(100, 1).estimatedOneRepMax, 100);
    expect(lift(100, 3).estimatedOneRepMax, closeTo(110, 1e-9));
  });
}
