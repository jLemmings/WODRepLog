import 'package:material_ui/material_ui.dart';

import '../../domain/qualifiers.dart';
import '../../domain/strength_tools.dart';
import '../../domain/workout_models.dart';
import '../../domain/workout_timer.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../common/widgets.dart';
import 'qualifier_labels.dart';

/// What the sheet returns: a saved entry, or a request to delete one.
sealed class QualifierSheetResult {
  const QualifierSheetResult();
}

class QualifierSaved extends QualifierSheetResult {
  const QualifierSaved(this.entry);
  final QualifierEntry entry;
}

class QualifierDeleted extends QualifierSheetResult {
  const QualifierDeleted(this.entry);
  final QualifierEntry entry;
}

/// [knownEvents] are offered as one-tap suggestions, newest first.
/// [initial] pre-fills a new attempt, e.g. a template from
/// [QualifierEntry.asTemplate] or a draft from a recorded session.
Future<QualifierSheetResult?> showQualifierEntrySheet(
  BuildContext context, {
  required WeightUnit unit,
  required List<String> knownEvents,
  QualifierEntry? existing,
  QualifierEntry? initial,
}) {
  return showModalBottomSheet<QualifierSheetResult>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _QualifierEntrySheet(
      unit: unit,
      knownEvents: knownEvents,
      existing: existing,
      initial: initial,
    ),
  );
}

class _QualifierEntrySheet extends StatefulWidget {
  const _QualifierEntrySheet({
    required this.unit,
    required this.knownEvents,
    this.existing,
    this.initial,
  });

  final WeightUnit unit;
  final List<String> knownEvents;
  final QualifierEntry? existing;
  final QualifierEntry? initial;

  @override
  State<_QualifierEntrySheet> createState() => _QualifierEntrySheetState();
}

class _QualifierEntrySheetState extends State<_QualifierEntrySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _event;
  late final TextEditingController _workout;
  late final TextEditingController _time;
  late final TextEditingController _rounds;
  late final TextEditingController _reps;
  late final TextEditingController _load;
  late final String _initialLoadText;
  late final TextEditingController _tiebreak;
  late final TextEditingController _notes;
  late QualifierDivision _division;
  late QualifierScoreType _scoreType;
  late bool _capped;
  late bool _submitted;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final base = existing ?? widget.initial;
    String text(Object? value) => value?.toString() ?? '';

    _event = TextEditingController(
      text: base?.event ?? widget.knownEvents.firstOrNull ?? '',
    );
    _workout = TextEditingController(text: base?.workout ?? '');
    _division = base?.division ?? QualifierDivision.rx;
    _scoreType = base?.scoreType ?? QualifierScoreType.time;
    // A template (empty id) has no score yet, which is not the same as
    // capped. A draft from a capped session is capped with reps to fill in.
    _capped = base != null && base.id.isNotEmpty && base.isCapped;
    _time = TextEditingController(
      text: base?.timeSeconds == null ? '' : formatSeconds(base!.timeSeconds!),
    );
    _rounds = TextEditingController(text: text(base?.rounds));
    _reps = TextEditingController(text: text(base?.reps));
    _initialLoadText = base?.loadKg == null
        ? ''
        : formatWeight(widget.unit.fromKg(base!.loadKg!));
    _load = TextEditingController(text: _initialLoadText);
    _tiebreak = TextEditingController(
      text: base?.tiebreakSeconds == null
          ? ''
          : formatSeconds(base!.tiebreakSeconds!),
    );
    _notes = TextEditingController(text: base?.notes ?? '');
    _submitted = base?.submitted ?? false;
    _date = base?.performedAt ?? DateTime.now();
  }

  @override
  void dispose() {
    for (final controller in [
      _event,
      _workout,
      _time,
      _rounds,
      _reps,
      _load,
      _tiebreak,
      _notes,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    setState(() {
      _date = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _date.hour,
        _date.minute,
      );
    });
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    int? whole(TextEditingController c) => int.tryParse(c.text.trim());
    final type = _scoreType;
    final timed = type == QualifierScoreType.time;
    final load = double.tryParse(_load.text.trim().replaceAll(',', '.'));

    final entry = QualifierEntry(
      id: widget.existing?.id ?? newId(),
      event: _event.text.trim(),
      workout: _workout.text.trim(),
      division: _division,
      scoreType: type,
      performedAt: _date,
      timeSeconds: timed && !_capped ? parseDuration(_time.text) : null,
      rounds: type == QualifierScoreType.roundsReps ? whole(_rounds) : null,
      reps: switch (type) {
        QualifierScoreType.time => _capped ? whole(_reps) : null,
        QualifierScoreType.reps => whole(_reps),
        QualifierScoreType.roundsReps => whole(_reps) ?? 0,
        QualifierScoreType.load => null,
      },
      loadKg: type == QualifierScoreType.load && load != null
          ? _loadKg(load)
          : null,
      tiebreakSeconds: parseDuration(_tiebreak.text),
      submitted: _submitted,
      videoSaved: (widget.existing ?? widget.initial)?.videoSaved ?? false,
      notes: _notes.text.trim(),
    );
    Navigator.of(context).pop(QualifierSaved(entry));
  }

  /// The field shows a rounded value (e.g. 220.46 lb). Unless it was edited,
  /// keep the stored kilograms so an edit elsewhere never shifts the score.
  double _loadKg(double shown) {
    final stored = (widget.existing ?? widget.initial)?.loadKg;
    if (stored != null && _load.text.trim() == _initialLoadText) return stored;
    return widget.unit.toKg(shown);
  }

  String? _required(String? value, String message) =>
      (value ?? '').trim().isEmpty ? message : null;

  String? _count(String? value, String message, {bool allowZero = true}) {
    final parsed = int.tryParse((value ?? '').trim());
    if (parsed == null || parsed < 0 || (!allowZero && parsed == 0)) {
      return message;
    }
    return null;
  }

  List<Widget> _scoreFields(AppLocalizations l10n) {
    TextFormField number(
      TextEditingController controller,
      String label,
      String? Function(String?) validator, {
      bool decimal = false,
    }) {
      return TextFormField(
        controller: controller,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        decoration: appInputDecoration(label: label),
        validator: validator,
      );
    }

    switch (_scoreType) {
      case QualifierScoreType.time:
        return [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _capped,
            onChanged: (value) => setState(() => _capped = value),
            title: Text(l10n.hitTimeCap),
          ),
          if (_capped)
            number(_reps, l10n.repsAtCap, (v) => _count(v, l10n.enterReps))
          else
            TextFormField(
              key: const ValueKey('qualifier-time'),
              controller: _time,
              keyboardType: TextInputType.datetime,
              decoration: appInputDecoration(label: l10n.finishTime),
              validator: (v) {
                final parsed = parseDuration(v ?? '');
                return parsed == null || parsed == 0 ? l10n.enterTime : null;
              },
            ),
        ];
      case QualifierScoreType.reps:
        return [number(_reps, l10n.reps, (v) => _count(v, l10n.enterReps))];
      case QualifierScoreType.roundsReps:
        return [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: number(
                  _rounds,
                  l10n.rounds,
                  (v) => _count(v, l10n.enterRounds),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: number(
                  _reps,
                  l10n.reps,
                  (v) => (v ?? '').trim().isEmpty
                      ? null
                      : _count(v, l10n.enterReps),
                ),
              ),
            ],
          ),
        ];
      case QualifierScoreType.load:
        return [
          number(_load, l10n.weightIn(widget.unit.symbol), (v) {
            final parsed = double.tryParse(
              (v ?? '').trim().replaceAll(',', '.'),
            );
            return parsed == null || parsed <= 0 ? l10n.enterWeight : null;
          }, decimal: true),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final existing = widget.existing;
    final suggestions = widget.knownEvents.take(4).toList();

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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      (existing == null
                              ? l10n.addQualifier
                              : l10n.editQualifier)
                          .toUpperCase(),
                      style: Chalk.headline(30),
                    ),
                  ),
                  if (existing != null)
                    IconButton(
                      tooltip: l10n.delete,
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () =>
                          Navigator.of(context).pop(QualifierDeleted(existing)),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('qualifier-event'),
                controller: _event,
                textCapitalization: TextCapitalization.words,
                decoration: appInputDecoration(
                  label: l10n.qualifierEvent,
                  hint: l10n.qualifierEventHint,
                ),
                validator: (v) => _required(v, l10n.enterEvent),
                onChanged: (_) => setState(() {}),
              ),
              if (suggestions.length > 1 ||
                  (suggestions.length == 1 &&
                      suggestions.first != _event.text.trim())) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final event in suggestions)
                      ActionChip(
                        label: Text(event),
                        onPressed: () => setState(() => _event.text = event),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('qualifier-workout'),
                controller: _workout,
                decoration: appInputDecoration(
                  label: l10n.qualifierWorkout,
                  hint: l10n.qualifierWorkoutHint,
                ),
                validator: (v) => _required(v, l10n.enterWorkout),
              ),
              const SizedBox(height: 20),
              FieldLabel(text: l10n.division),
              const SizedBox(height: 8),
              SegmentedButton<QualifierDivision>(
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
              const SizedBox(height: 20),
              FieldLabel(text: l10n.scoredBy),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final type in QualifierScoreType.values)
                    ChoiceChip(
                      label: Text(scoreTypeLabel(l10n, type)),
                      selected: type == _scoreType,
                      onSelected: (_) => setState(() => _scoreType = type),
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: type == _scoreType ? Chalk.paper : Chalk.ink,
                      ),
                      side: BorderSide(
                        color: type == _scoreType ? Chalk.ink : Chalk.line,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              ..._scoreFields(l10n),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tiebreak,
                keyboardType: TextInputType.datetime,
                decoration: appInputDecoration(label: l10n.tiebreakOptional),
                validator: (v) =>
                    (v ?? '').trim().isEmpty || parseDuration(v!) != null
                    ? null
                    : l10n.enterTime,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_rounded),
                label: Text(formatDate(context, _date)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _submitted,
                onChanged: (value) => setState(() => _submitted = value),
                title: Text(l10n.submitted),
                subtitle: Text(l10n.submittedSubtitle),
              ),
              TextFormField(
                controller: _notes,
                textCapitalization: TextCapitalization.sentences,
                maxLines: null,
                decoration: appInputDecoration(
                  label: l10n.notes,
                  hint: l10n.notesHint,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(l10n.saveQualifier),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
