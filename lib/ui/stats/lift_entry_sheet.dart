import 'package:material_ui/material_ui.dart';

import '../../domain/lift_stats.dart';
import '../../domain/strength_tools.dart';
import '../../domain/workout_models.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../common/widgets.dart';
import 'preset_lifts.dart';

/// What the sheet returns: a saved entry, or a request to delete one.
sealed class LiftSheetResult {
  const LiftSheetResult();
}

class LiftSaved extends LiftSheetResult {
  const LiftSaved(this.entry);
  final LiftEntry entry;
}

class LiftDeleted extends LiftSheetResult {
  const LiftDeleted(this.id);
  final String id;
}

Future<LiftSheetResult?> showLiftEntrySheet(
  BuildContext context, {
  required WeightUnit unit,
  String initialLiftName = '',
  LiftEntry? existing,
}) {
  return showModalBottomSheet<LiftSheetResult>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _LiftEntrySheet(
      unit: unit,
      initialLiftName: initialLiftName,
      existing: existing,
    ),
  );
}

class _LiftEntrySheet extends StatefulWidget {
  const _LiftEntrySheet({
    required this.unit,
    required this.initialLiftName,
    this.existing,
  });

  final WeightUnit unit;
  final String initialLiftName;
  final LiftEntry? existing;

  @override
  State<_LiftEntrySheet> createState() => _LiftEntrySheetState();
}

class _LiftEntrySheetState extends State<_LiftEntrySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _weight;
  late final String _initialWeightText;
  late final TextEditingController _reps;
  late final TextEditingController _notes;
  late final List<String> _liftNames;
  String? _liftName;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final initialLift = (existing?.liftName ?? widget.initialLiftName).trim();
    _liftNames = [
      if (initialLift.isNotEmpty && !presetLiftNames.contains(initialLift))
        initialLift,
      ...presetLiftNames,
    ];
    _liftName = initialLift.isEmpty ? null : initialLift;
    _initialWeightText = existing == null
        ? ''
        : formatWeight(widget.unit.fromKg(existing.weight));
    _weight = TextEditingController(text: _initialWeightText);
    _reps = TextEditingController(text: existing?.reps.toString() ?? '');
    _notes = TextEditingController(text: existing?.notes ?? '');
    _date = existing?.performedAt ?? DateTime.now();
  }

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    _notes.dispose();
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
    final existing = widget.existing;
    // The field shows a rounded value (e.g. 220.46 lb). Unless it was edited,
    // keep the stored kilograms so editing reps or notes never shifts it.
    final weight = existing != null && _weight.text == _initialWeightText
        ? existing.weight
        : widget.unit.toKg(double.parse(_weight.text.replaceAll(',', '.')));
    final entry = LiftEntry(
      id: existing?.id ?? newId(),
      liftName: _liftName!.trim(),
      weight: weight,
      reps: int.parse(_reps.text),
      performedAt: _date,
      notes: _notes.text.trim(),
    );
    Navigator.of(context).pop(LiftSaved(entry));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final existing = widget.existing;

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
                      existing == null ? l10n.addLift : l10n.editLift,
                      style: Chalk.headline(
                        30,
                      ).copyWith(color: Chalk.ink, fontWeight: FontWeight.w900),
                    ),
                  ),
                  if (existing != null)
                    IconButton(
                      tooltip: l10n.delete,
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () =>
                          Navigator.of(context).pop(LiftDeleted(existing.id)),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _liftName,
                isExpanded: true,
                menuMaxHeight: 360,
                decoration: appInputDecoration(hint: l10n.chooseLift),
                dropdownColor: Chalk.paper,
                items: [
                  for (final lift in _liftNames)
                    DropdownMenuItem(
                      value: lift,
                      child: Text(lift, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => setState(() => _liftName = value),
                validator: (value) => value == null || value.trim().isEmpty
                    ? l10n.chooseLift
                    : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _weight,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: appInputDecoration(
                        label: l10n.weightIn(widget.unit.symbol),
                      ),
                      validator: (value) {
                        final parsed = double.tryParse(
                          (value ?? '').replaceAll(',', '.'),
                        );
                        return parsed == null || parsed <= 0
                            ? l10n.enterWeight
                            : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _reps,
                      keyboardType: TextInputType.number,
                      decoration: appInputDecoration(label: l10n.reps),
                      validator: (value) {
                        final parsed = int.tryParse(value ?? '');
                        return parsed == null || parsed <= 0
                            ? l10n.enterReps
                            : null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_rounded),
                label: Text(formatDate(context, _date)),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                textCapitalization: TextCapitalization.sentences,
                decoration: appInputDecoration(label: l10n.notes),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(l10n.saveLift),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
