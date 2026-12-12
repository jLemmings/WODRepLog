import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../domain/qualifiers.dart';
import '../../domain/workout_models.dart';
import '../../domain/workout_timer.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../common/widgets.dart';
import '../qualifiers/qualifier_labels.dart';
import 'recorder_screen.dart';
import 'stepper_cards.dart';
import 'workout_labels.dart';
import 'workout_run_screen.dart';

class WorkoutSetupScreen extends StatefulWidget {
  const WorkoutSetupScreen({
    super.key,
    required this.initialConfiguration,
    this.initialName = '',
    this.preset,
    this.qualifier,
  });

  final WorkoutTimerConfiguration initialConfiguration;
  final String initialName;

  /// Set when editing a saved workout, so "save" updates it.
  final WorkoutPreset? preset;

  /// Set to record a qualifier attempt: event, workout and division are
  /// asked for here, shown in the video overlay, and the result is saved as
  /// a qualifier attempt.
  final QualifierEntry? qualifier;

  @override
  State<WorkoutSetupScreen> createState() => _WorkoutSetupScreenState();
}

class _WorkoutSetupScreenState extends State<WorkoutSetupScreen> {
  late WorkoutTimerType _type;
  late int _work;
  late int _rest;
  late int _rounds;
  late int _timerCountdown;
  late int _recordingCountdown;
  late bool _recordProof;
  late final TextEditingController _nameController;
  late final TextEditingController _athleteController;
  late final TextEditingController _eventController;
  late QualifierDivision _division;
  late QualifierScoreType _scoreType;
  bool _initialized = false;

  bool get _isQualifier => widget.qualifier != null;

  @override
  void initState() {
    super.initState();
    final config = widget.initialConfiguration;
    _type = config.type;
    _work = config.workSeconds;
    _rest = config.restSeconds;
    _rounds = config.rounds;
    _nameController = TextEditingController(
      text: widget.qualifier?.workout ?? widget.initialName,
    );
    _athleteController = TextEditingController();
    _eventController = TextEditingController();
    _division = widget.qualifier?.division ?? QualifierDivision.rx;
    _scoreType = widget.qualifier?.scoreType ?? QualifierScoreType.time;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final settings = AppScope.of(context).settings;
    _timerCountdown = settings.timerCountdownSeconds;
    _recordingCountdown = settings.recordingCountdownSeconds;
    final hasCamera = AppScope.of(context).cameras.isNotEmpty;
    // Qualifier attempts are filmed by default.
    _recordProof = hasCamera && (_isQualifier || settings.recordProof);
    _athleteController.text = settings.athleteName;
    final qualifierEvent = widget.qualifier?.event.trim() ?? '';
    _eventController.text = qualifierEvent.isNotEmpty
        ? qualifierEvent
        : settings.eventName;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _athleteController.dispose();
    _eventController.dispose();
    super.dispose();
  }

  WorkoutTimerConfiguration get _configuration => WorkoutTimerConfiguration(
    type: _type,
    workSeconds: _work,
    restSeconds: _type == WorkoutTimerType.tabata ? _rest : 0,
    rounds: _type == WorkoutTimerType.emom || _type == WorkoutTimerType.tabata
        ? _rounds
        : 0,
  );

  String _workoutName(AppLocalizations l10n) {
    final name = _nameController.text.trim();
    return name.isEmpty ? timerTypeTitle(l10n, _type) : name;
  }

  /// Switches the timer format with sensible defaults (qualifier mode).
  void _setType(WorkoutTimerType type) {
    final defaults = switch (type) {
      WorkoutTimerType.amrap => WorkoutTimerConfiguration.amrap(
        totalSeconds: 12 * 60,
      ),
      WorkoutTimerType.forTime => WorkoutTimerConfiguration.forTime(
        totalSeconds: 15 * 60,
      ),
      WorkoutTimerType.emom => WorkoutTimerConfiguration.emom(
        rounds: 10,
        intervalSeconds: 60,
      ),
      WorkoutTimerType.tabata => WorkoutTimerConfiguration.tabata(
        rounds: 8,
        workSeconds: 20,
        restSeconds: 10,
      ),
    };
    setState(() {
      _type = type;
      _work = defaults.workSeconds;
      _rest = defaults.restSeconds;
      _rounds = defaults.rounds;
      _scoreType = switch (type) {
        WorkoutTimerType.forTime => QualifierScoreType.time,
        WorkoutTimerType.amrap => QualifierScoreType.roundsReps,
        WorkoutTimerType.emom ||
        WorkoutTimerType.tabata => QualifierScoreType.reps,
      };
    });
  }

  Future<void> _start() async {
    final l10n = AppLocalizations.of(context);
    final deps = AppScope.of(context);
    if (_work <= 0 || (_configuration.hasRounds && _rounds <= 0)) {
      showMessage(context, l10n.invalidTimer);
      return;
    }
    final event = _eventController.text.trim();
    final workout = _nameController.text.trim();
    if (_isQualifier && (event.isEmpty || workout.isEmpty)) {
      showMessage(context, event.isEmpty ? l10n.enterEvent : l10n.enterWorkout);
      return;
    }

    await deps.settings.setTimerCountdownSeconds(_timerCountdown);
    await deps.settings.setRecordingCountdownSeconds(_recordingCountdown);
    if (!_isQualifier) await deps.settings.setRecordProof(_recordProof);
    if (_recordProof) {
      await deps.settings.setAthleteName(_athleteController.text);
      // The qualifier event belongs to the attempt, not the default setting.
      if (!_isQualifier) await deps.settings.setEventName(event);
    }
    if (!mounted) return;

    final setup = SessionSetup(
      // In qualifier mode this is the overlay's workout line, e.g. "26.1 · Rx".
      name: _isQualifier
          ? '$workout · ${divisionLabel(l10n, _division)}'
          : _workoutName(l10n),
      configuration: _configuration,
      countdownSeconds: _recordProof ? _recordingCountdown : _timerCountdown,
      athleteName: _athleteController.text.trim(),
      eventName: event,
      qualifier: _isQualifier
          ? QualifierEntry(
              id: '',
              event: event,
              workout: workout,
              division: _division,
              scoreType: _scoreType,
              performedAt: DateTime.now(),
            )
          : null,
    );
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => _recordProof
            ? RecorderScreen(setup: setup)
            : WorkoutRunScreen(setup: setup),
      ),
    );
  }

  Future<void> _savePreset() async {
    final l10n = AppLocalizations.of(context);
    final workouts = AppScope.of(context).workouts;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _NameDialog(initial: _workoutName(l10n)),
    );
    if (name == null || name.trim().isEmpty) return;
    await workouts.savePreset(
      WorkoutPreset(
        id: widget.preset?.id ?? newId(),
        name: name.trim(),
        description: widget.preset?.description ?? '',
        configuration: _configuration,
      ),
    );
    if (!mounted) return;
    // The title shows the name, so rebuild with it.
    setState(() => _nameController.text = name.trim());
    showMessage(context, l10n.presetSaved);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasCamera = AppScope.of(context).cameras.isNotEmpty;

    return TimerSettingsLayout(
      title: _nameController.text.trim().isEmpty
          ? (_isQualifier ? l10n.recordAttempt : timerTypeTitle(l10n, _type))
          : _nameController.text.trim(),
      totalLabel: l10n.totalDuration(
        formatSeconds(_configuration.totalWorkoutSeconds),
      ),
      primaryLabel: _recordProof ? l10n.startRecording : l10n.startTimer,
      primaryIcon: _recordProof
          ? Icons.videocam_rounded
          : Icons.play_arrow_rounded,
      onPrimaryPressed: _start,
      actions: [
        if (!_isQualifier)
          CircleIconButton(
            tooltip: l10n.saveAsPreset,
            icon: Icons.bookmark_add_outlined,
            onPressed: _savePreset,
          ),
      ],
      content: [
        if (_isQualifier)
          ..._qualifierFields(l10n)
        else
          SettingRow(
            label: l10n.workoutName,
            helper: timerTypeDescription(l10n, _type),
            child: TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: timerTypeTitle(l10n, _type),
              ),
            ),
          ),
        ..._timerFields(l10n),
        TimerNumberStepperCard(
          label: l10n.countdownSeconds,
          helper: l10n.countdownCaption,
          value: _recordProof ? _recordingCountdown : _timerCountdown,
          minValue: 0,
          maxValue: 60,
          onChanged: (value) => setState(() {
            if (_recordProof) {
              _recordingCountdown = value;
            } else {
              _timerCountdown = value;
            }
          }),
        ),
        SettingRow(
          label: l10n.recordProofTitle,
          helper: hasCamera ? l10n.recordProofSubtitle : l10n.noCamera,
          trailing: Switch(
            value: _recordProof,
            onChanged: hasCamera
                ? (value) => setState(() => _recordProof = value)
                : null,
          ),
          child: !_recordProof
              ? const SizedBox.shrink()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _athleteController,
                      textCapitalization: TextCapitalization.words,
                      decoration: appInputDecoration(
                        label: l10n.athleteName,
                        hint: l10n.athleteNameHint,
                      ),
                    ),
                    // Qualifier mode asks for the event above.
                    if (!_isQualifier) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _eventController,
                        textCapitalization: TextCapitalization.words,
                        decoration: appInputDecoration(
                          label: l10n.eventName,
                          hint: l10n.eventNameHint,
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  List<Widget> _qualifierFields(AppLocalizations l10n) {
    return [
      SettingRow(
        label: l10n.qualifierEvent,
        child: TextField(
          key: const ValueKey('setup-qualifier-event'),
          controller: _eventController,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(hintText: l10n.qualifierEventHint),
        ),
      ),
      SettingRow(
        label: l10n.qualifierWorkout,
        child: TextField(
          key: const ValueKey('setup-qualifier-workout'),
          controller: _nameController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: l10n.qualifierWorkoutHint),
        ),
      ),
      SettingRow(
        label: l10n.division,
        child: SegmentedButton<QualifierDivision>(
          showSelectedIcon: false,
          segments: [
            for (final division in QualifierDivision.values)
              ButtonSegment(
                value: division,
                label: Text(divisionLabel(l10n, division)),
              ),
          ],
          selected: {_division},
          onSelectionChanged: (value) =>
              setState(() => _division = value.first),
        ),
      ),
      SettingRow(
        label: l10n.timerFormat,
        helper: timerTypeDescription(l10n, _type),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final type in WorkoutTimerType.values)
              ChoiceChip(
                label: Text(timerTypeTitle(l10n, type)),
                selected: type == _type,
                onSelected: (_) => _setType(type),
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: type == _type ? Chalk.paper : Chalk.ink,
                ),
                side: BorderSide(color: type == _type ? Chalk.ink : Chalk.line),
              ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _timerFields(AppLocalizations l10n) {
    TimerTimeStepperCard timeCard({
      required String label,
      required String helper,
      required int value,
      required ValueChanged<int> onChanged,
    }) {
      return TimerTimeStepperCard(
        label: label,
        helper: helper,
        minutes: value ~/ 60,
        seconds: value % 60,
        onMinutesChanged: (minutes) =>
            setState(() => onChanged(minutes * 60 + value % 60)),
        onSecondsChanged: (seconds) =>
            setState(() => onChanged((value ~/ 60) * 60 + seconds)),
      );
    }

    switch (_type) {
      case WorkoutTimerType.amrap:
        return [
          timeCard(
            label: l10n.duration,
            helper: l10n.durationHelper,
            value: _work,
            onChanged: (value) => _work = value,
          ),
        ];
      case WorkoutTimerType.forTime:
        return [
          timeCard(
            label: l10n.timeCap,
            helper: l10n.timeCapHelper,
            value: _work,
            onChanged: (value) => _work = value,
          ),
        ];
      case WorkoutTimerType.emom:
        return [
          TimerNumberStepperCard(
            label: l10n.rounds,
            helper: l10n.roundsHelper,
            value: _rounds,
            maxValue: 100,
            onChanged: (value) => setState(() => _rounds = value),
          ),
          timeCard(
            label: l10n.intervalLength,
            helper: l10n.intervalLengthHelper,
            value: _work,
            onChanged: (value) => _work = value,
          ),
        ];
      case WorkoutTimerType.tabata:
        return [
          TimerNumberStepperCard(
            label: l10n.rounds,
            helper: l10n.tabataRoundsHelper,
            value: _rounds,
            maxValue: 50,
            onChanged: (value) => setState(() => _rounds = value),
          ),
          timeCard(
            label: l10n.workInterval,
            helper: l10n.workIntervalHelper,
            value: _work,
            onChanged: (value) => _work = value,
          ),
          timeCard(
            label: l10n.restInterval,
            helper: l10n.restIntervalHelper,
            value: _rest,
            onChanged: (value) => _rest = value,
          ),
        ];
    }
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.saveAsPreset),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: l10n.workoutName),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
