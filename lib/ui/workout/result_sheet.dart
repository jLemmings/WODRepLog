import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/workout_session_controller.dart';
import '../../domain/workout_models.dart';
import '../../domain/workout_timer.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../common/widgets.dart';
import 'workout_labels.dart';

/// Builds the result to prefill the sheet from a finished session.
WorkoutResult resultFromSession({
  required SessionSetup setup,
  required WorkoutSessionController controller,
  bool videoSaved = false,
}) {
  final config = setup.configuration!;
  final elapsed = controller.elapsedSeconds;
  final capped = elapsed >= config.totalWorkoutSeconds;
  return WorkoutResult(
    id: newId(),
    name: setup.name,
    configuration: config,
    performedAt: DateTime.now(),
    elapsedSeconds: elapsed,
    finishSeconds: config.type == WorkoutTimerType.forTime && !capped
        ? elapsed
        : null,
    rounds: config.type == WorkoutTimerType.amrap
        ? controller.roundsCompleted
        : null,
    reps: config.type == WorkoutTimerType.amrap ? 0 : null,
    videoSaved: videoSaved,
  );
}

/// Lets the user confirm or correct a score. Returns the edited result, or
/// null when dismissed.
Future<WorkoutResult?> showResultSheet(
  BuildContext context,
  WorkoutResult initial, {
  bool isEditing = false,
}) {
  return showModalBottomSheet<WorkoutResult>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _ResultSheet(initial: initial, isEditing: isEditing),
  );
}

class _ResultSheet extends StatefulWidget {
  const _ResultSheet({required this.initial, required this.isEditing});

  final WorkoutResult initial;
  final bool isEditing;

  @override
  State<_ResultSheet> createState() => _ResultSheetState();
}

class _ResultSheetState extends State<_ResultSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _time;
  late final TextEditingController _rounds;
  late final TextEditingController _reps;
  late final TextEditingController _notes;
  late bool _capped;

  WorkoutTimerType get _type => widget.initial.type;

  @override
  void initState() {
    super.initState();
    final result = widget.initial;
    _name = TextEditingController(text: result.name);
    _capped = _type == WorkoutTimerType.forTime && result.finishSeconds == null;
    _time = TextEditingController(
      text: formatSeconds(result.finishSeconds ?? result.elapsedSeconds),
    );
    _rounds = TextEditingController(text: '${result.rounds ?? 0}');
    _reps = TextEditingController(text: '${result.reps ?? 0}');
    _notes = TextEditingController(text: result.notes);
  }

  @override
  void dispose() {
    for (final controller in [_name, _time, _rounds, _reps, _notes]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final finish = _type == WorkoutTimerType.forTime && !_capped
        ? parseDuration(_time.text)
        : null;
    Navigator.of(context).pop(
      widget.initial.copyWith(
        name: _name.text.trim().isEmpty
            ? widget.initial.name
            : _name.text.trim(),
        finishSeconds: () => finish,
        rounds: () => _type == WorkoutTimerType.amrap
            ? int.tryParse(_rounds.text) ?? 0
            : null,
        reps: () => _type == WorkoutTimerType.amrap
            ? int.tryParse(_reps.text) ?? 0
            : null,
        notes: _notes.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final digits = [FilteringTextInputFormatter.digitsOnly];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.isEditing ? l10n.editResult : l10n.saveResult,
                style: Chalk.headline(30)
                    .copyWith(color: Chalk.ink, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Text(
                '${timerTypeTitle(l10n, _type)} · '
                '${describeConfiguration(l10n, widget.initial.configuration)}',
                style: TextStyle(color: Chalk.muted),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: appInputDecoration(label: l10n.workoutName),
              ),
              const SizedBox(height: 12),
              if (_type == WorkoutTimerType.forTime) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _capped,
                  title: Text(l10n.cappedQuestion),
                  onChanged: (value) => setState(() => _capped = value),
                ),
                if (!_capped)
                  TextFormField(
                    controller: _time,
                    keyboardType: TextInputType.datetime,
                    decoration: appInputDecoration(
                      label: l10n.finishTime,
                      hint: '07:32',
                    ),
                    validator: (value) => parseDuration(value ?? '') == null
                        ? l10n.invalidTime
                        : null,
                  ),
              ],
              if (_type == WorkoutTimerType.amrap)
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _rounds,
                        keyboardType: TextInputType.number,
                        inputFormatters: digits,
                        decoration: appInputDecoration(label: l10n.rounds),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _reps,
                        keyboardType: TextInputType.number,
                        inputFormatters: digits,
                        decoration: appInputDecoration(label: l10n.extraReps),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: appInputDecoration(
                  label: l10n.notes,
                  hint: l10n.notesHint,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(l10n.save),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Parses "mm:ss", "h:mm:ss" or plain seconds.
int? parseDuration(String input) {
  final parts = input.trim().split(':');
  if (parts.isEmpty || parts.length > 3) return null;
  var total = 0;
  for (final part in parts) {
    final value = int.tryParse(part);
    if (value == null || value < 0) return null;
    total = total * 60 + value;
  }
  return total;
}
