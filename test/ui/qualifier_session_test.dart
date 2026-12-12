import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/domain/qualifiers.dart';
import 'package:wodreplog/domain/workout_timer.dart';
import 'package:wodreplog/ui/qualifiers/qualifier_session.dart';

QualifierEntry template(QualifierScoreType type) => QualifierEntry(
  id: '',
  event: 'Open 2026',
  workout: '26.2',
  division: QualifierDivision.scaled,
  scoreType: type,
  performedAt: DateTime(2026),
);

void main() {
  final forTime = WorkoutTimerConfiguration.forTime(totalSeconds: 600);
  final amrap = WorkoutTimerConfiguration.amrap(totalSeconds: 720);

  test('a For Time finish before the cap becomes the time', () {
    final draft = qualifierFromSession(
      template: template(QualifierScoreType.time),
      configuration: forTime,
      elapsedSeconds: 522,
      roundsCompleted: 0,
      videoSaved: true,
    );
    expect(draft.timeSeconds, 522);
    expect(draft.isCapped, isFalse);
    expect(draft.videoSaved, isTrue);
    expect(draft.id, isNotEmpty);
    expect(draft.event, 'Open 2026');
    expect(draft.division, QualifierDivision.scaled);
  });

  test('reaching the cap leaves a capped draft with reps to fill in', () {
    final draft = qualifierFromSession(
      template: template(QualifierScoreType.time),
      configuration: forTime,
      elapsedSeconds: 600,
      roundsCompleted: 0,
    );
    expect(draft.isCapped, isTrue);
    expect(draft.reps, isNull);
  });

  test('AMRAP rounds carry over to a rounds + reps score', () {
    final draft = qualifierFromSession(
      template: template(QualifierScoreType.roundsReps),
      configuration: amrap,
      elapsedSeconds: 720,
      roundsCompleted: 6,
    );
    expect(draft.rounds, 6);
    expect(draft.reps, 0);
  });

  test('timed workouts start with a For Time cap, others with an AMRAP', () {
    expect(
      defaultQualifierConfiguration(QualifierScoreType.time).type,
      WorkoutTimerType.forTime,
    );
    expect(
      defaultQualifierConfiguration(QualifierScoreType.load).type,
      WorkoutTimerType.amrap,
    );
  });
}
