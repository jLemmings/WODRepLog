import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wodreplog/domain/qualifiers.dart';
import 'package:wodreplog/domain/strength_tools.dart';
import 'package:wodreplog/domain/workout_models.dart';
import 'package:wodreplog/domain/workout_timer.dart';
import 'package:wodreplog/l10n/app_localizations.dart';
import 'package:wodreplog/ui/history/history_tab.dart';
import 'package:wodreplog/ui/qualifiers/qualifier_labels.dart';
import 'package:wodreplog/ui/workout/workout_labels.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final de = lookupAppLocalizations(const Locale('de'));

  final amrap = WorkoutTimerConfiguration.amrap(totalSeconds: 1200);
  final forTime = WorkoutTimerConfiguration.forTime(totalSeconds: 900);
  final emom = WorkoutTimerConfiguration.emom(rounds: 30, intervalSeconds: 60);
  final tabata = WorkoutTimerConfiguration.tabata(
    rounds: 8,
    workSeconds: 20,
    restSeconds: 10,
  );

  WorkoutResult result(
    WorkoutTimerConfiguration config, {
    int elapsed = 600,
    int? finish,
    int? rounds,
    int? reps,
  }) => WorkoutResult(
    id: 'r',
    name: 'Test',
    configuration: config,
    performedAt: DateTime(2026, 3, 4),
    elapsedSeconds: elapsed,
    finishSeconds: finish,
    rounds: rounds,
    reps: reps,
  );

  group('timer type labels', () {
    test('every type has a title, description and icon', () {
      for (final l10n in [en, de]) {
        for (final type in WorkoutTimerType.values) {
          expect(timerTypeTitle(l10n, type), isNotEmpty);
          expect(timerTypeDescription(l10n, type), isNotEmpty);
        }
      }
      final icons = WorkoutTimerType.values.map(timerTypeIcon).toSet();
      expect(icons, hasLength(WorkoutTimerType.values.length));
    });

    test('titles stay the same across languages', () {
      expect(timerTypeTitle(en, WorkoutTimerType.amrap), 'AMRAP');
      expect(timerTypeTitle(de, WorkoutTimerType.amrap), 'AMRAP');
      expect(timerTypeTitle(en, WorkoutTimerType.forTime), 'For Time');
    });
  });

  test('describeConfiguration summarizes each format', () {
    expect(describeConfiguration(en, amrap), '20:00');
    expect(describeConfiguration(en, forTime), '15:00 cap');
    expect(describeConfiguration(en, emom), '30 × 01:00');
    expect(describeConfiguration(en, tabata), '8 × 00:20 / 00:10');
  });

  group('describeScore', () {
    test('For Time shows the finish or capped', () {
      expect(describeScore(en, result(forTime, finish: 452)), '07:32');
      expect(describeScore(en, result(forTime)), 'Capped');
    });

    test('AMRAP shows rounds and reps, or the time without a score', () {
      expect(
        describeScore(en, result(amrap, rounds: 5, reps: 12)),
        '5 rounds + 12 reps',
      );
      expect(describeScore(en, result(amrap, rounds: 5)), '5 rounds + 0 reps');
      expect(describeScore(en, result(amrap, elapsed: 1200)), '20:00');
    });

    test('EMOM and Tabata show the completed time', () {
      expect(
        describeScore(en, result(emom, elapsed: 1800)),
        'Completed in 30:00',
      );
      expect(
        describeScore(en, result(tabata, elapsed: 230)),
        'Completed in 03:50',
      );
    });
  });

  group('compactScore', () {
    test('short scores for the history list', () {
      expect(compactScore(en, result(forTime, finish: 402)), '06:42');
      expect(compactScore(en, result(forTime)), 'Capped');
      expect(compactScore(en, result(amrap, rounds: 18, reps: 10)), '18 + 10');
      expect(compactScore(en, result(amrap, rounds: 18)), '18 + 0');
      expect(compactScore(en, result(amrap, elapsed: 75)), '01:15');
      expect(compactScore(en, result(emom, elapsed: 1800)), '30:00');
      expect(compactScore(en, result(tabata, reps: 96)), '96 reps');
    });
  });

  test('overlay labels come from the active language', () {
    final english = overlayLabelsOf(en);
    expect(english.athlete, 'Athlete');
    expect(english.remainingSuffix, 'remaining');
    expect(english.amrap, 'AMRAP');

    final german = overlayLabelsOf(de);
    expect(german.athlete, de.athlete);
    expect(german.athlete, isNot(english.athlete));
  });

  group('qualifier labels', () {
    QualifierEntry entry(
      QualifierScoreType type, {
      int? time,
      int? rounds,
      int? reps,
      double? load,
    }) => QualifierEntry(
      id: 'q',
      event: 'Open 2026',
      workout: '26.1',
      division: QualifierDivision.rx,
      scoreType: type,
      performedAt: DateTime(2026, 2, 27),
      timeSeconds: time,
      rounds: rounds,
      reps: reps,
      loadKg: load,
    );

    test('divisions and score types are labelled in both languages', () {
      for (final l10n in [en, de]) {
        for (final division in QualifierDivision.values) {
          expect(divisionLabel(l10n, division), isNotEmpty);
        }
        for (final type in QualifierScoreType.values) {
          expect(scoreTypeLabel(l10n, type), isNotEmpty);
        }
      }
      expect(divisionLabel(en, QualifierDivision.foundations), 'Foundations');
      expect(
        scoreTypeLabel(en, QualifierScoreType.roundsReps),
        'Rounds + reps',
      );
    });

    test('scores per type', () {
      const kg = WeightUnit.kg;
      expect(
        qualifierScore(en, entry(QualifierScoreType.time, time: 522), kg),
        '08:42',
      );
      expect(
        qualifierScore(en, entry(QualifierScoreType.time, reps: 12), kg),
        'CAP + 12',
      );
      expect(qualifierScore(en, entry(QualifierScoreType.time), kg), 'CAP + 0');
      expect(
        qualifierScore(en, entry(QualifierScoreType.reps, reps: 214), kg),
        '214 reps',
      );
      expect(
        qualifierScore(
          en,
          entry(QualifierScoreType.roundsReps, rounds: 5, reps: 14),
          kg,
        ),
        '5 + 14',
      );
      expect(
        qualifierScore(en, entry(QualifierScoreType.load, load: 102.5), kg),
        '102.5 kg',
      );
    });

    test('loads are shown in the chosen unit', () {
      expect(
        qualifierScore(
          en,
          entry(QualifierScoreType.load, load: 100),
          WeightUnit.lb,
        ),
        '220.46 lb',
      );
    });
  });
}
