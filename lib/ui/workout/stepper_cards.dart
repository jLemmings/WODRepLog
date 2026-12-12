import 'package:material_ui/material_ui.dart';

import '../../theme.dart';
import '../common/widgets.dart';

/// Page frame for configuring a workout: back button, a condensed title,
/// the settings as a log-style list and an ink start button at the bottom.
class TimerSettingsLayout extends StatelessWidget {
  const TimerSettingsLayout({
    super.key,
    required this.title,
    required this.content,
    required this.primaryLabel,
    required this.onPrimaryPressed,
    this.primaryIcon = Icons.play_arrow_rounded,
    this.totalLabel,
    this.actions = const [],
  });

  final String title;
  final List<Widget> content;
  final String primaryLabel;
  final IconData primaryIcon;
  final VoidCallback onPrimaryPressed;

  /// Shown above the start button, e.g. "Total 10:00".
  final String? totalLabel;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        leadingWidth: 72,
        leading: Padding(
          padding: const EdgeInsets.only(left: 24),
          child: CircleIconButton(
            icon: Icons.arrow_back_rounded,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        actions: [...actions, const SizedBox(width: 16)],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              children: [
                Text(title.toUpperCase(), style: Chalk.headline(48)),
                const SizedBox(height: 20),
                const InkRule(),
                ...content,
              ],
            ),
          ),
          DecoratedBox(
            decoration: const BoxDecoration(
              color: Chalk.ground,
              border: Border(top: BorderSide(color: Chalk.line)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (totalLabel != null) ...[
                      Text(
                        totalLabel!,
                        textAlign: TextAlign.center,
                        style: Chalk.caption,
                      ),
                      const SizedBox(height: 10),
                    ],
                    FilledButton.icon(
                      onPressed: onPrimaryPressed,
                      icon: Icon(primaryIcon),
                      label: Text(
                        primaryLabel.toUpperCase(),
                        style: const TextStyle(
                          fontFamily: Chalk.display,
                          fontWeight: FontWeight.w800,
                          fontSize: 24,
                          letterSpacing: 1,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(64),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A setting row: uppercase label and helper text above the control.
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.label,
    required this.child,
    this.helper,
    this.trailing,
  });

  final String label;
  final String? helper;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Chalk.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: FieldLabel(text: label, caption: helper),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class TimerTimeStepperCard extends StatelessWidget {
  const TimerTimeStepperCard({
    super.key,
    required this.label,
    required this.minutes,
    required this.seconds,
    required this.onMinutesChanged,
    required this.onSecondsChanged,
    this.helper,
    this.minuteStep = 1,
    this.secondStep = 5,
    this.maxMinutes = 99,
    this.maxSeconds = 55,
  });

  final String label;
  final int minutes;
  final int seconds;
  final ValueChanged<int> onMinutesChanged;
  final ValueChanged<int> onSecondsChanged;
  final String? helper;
  final int minuteStep;
  final int secondStep;
  final int maxMinutes;
  final int maxSeconds;

  @override
  Widget build(BuildContext context) {
    final display =
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
    return SettingRow(
      label: label,
      helper: helper,
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(display, style: Chalk.numerals(64)),
            ),
          ),
          Column(
            children: [
              _StepPair(
                unit: 'MIN',
                onDecrease: minutes > 0
                    ? () => onMinutesChanged(
                        (minutes - minuteStep).clamp(0, maxMinutes).toInt(),
                      )
                    : null,
                onIncrease: minutes < maxMinutes
                    ? () => onMinutesChanged(
                        (minutes + minuteStep).clamp(0, maxMinutes).toInt(),
                      )
                    : null,
              ),
              const SizedBox(height: 8),
              _StepPair(
                unit: 'SEC',
                onDecrease: seconds > 0
                    ? () => onSecondsChanged(
                        (seconds - secondStep).clamp(0, maxSeconds).toInt(),
                      )
                    : null,
                onIncrease: seconds < maxSeconds
                    ? () => onSecondsChanged(
                        (seconds + secondStep).clamp(0, maxSeconds).toInt(),
                      )
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class TimerNumberStepperCard extends StatelessWidget {
  const TimerNumberStepperCard({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.helper,
    this.minValue = 1,
    this.maxValue = 99,
    this.step = 1,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final String? helper;
  final int minValue;
  final int maxValue;
  final int step;

  @override
  Widget build(BuildContext context) {
    return SettingRow(
      label: label,
      helper: helper,
      child: Row(
        children: [
          Expanded(child: Text('$value', style: Chalk.numerals(64))),
          _StepPair(
            onDecrease: value > minValue
                ? () => onChanged(
                    (value - step).clamp(minValue, maxValue).toInt(),
                  )
                : null,
            onIncrease: value < maxValue
                ? () => onChanged(
                    (value + step).clamp(minValue, maxValue).toInt(),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// Round − and + buttons, with an optional unit between them.
class _StepPair extends StatelessWidget {
  const _StepPair({
    required this.onDecrease,
    required this.onIncrease,
    this.unit,
  });

  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final unit = this.unit;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepButton(
          icon: Icons.remove_rounded,
          tooltip: unit == null ? '−' : '− $unit',
          onPressed: onDecrease,
        ),
        SizedBox(
          width: unit == null ? 10 : 44,
          child: unit == null
              ? null
              : Text(unit, textAlign: TextAlign.center, style: Chalk.label),
        ),
        _StepButton(
          icon: Icons.add_rounded,
          tooltip: unit == null ? '+' : '+ $unit',
          onPressed: onIncrease,
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        fixedSize: const Size(48, 48),
        foregroundColor: Chalk.ink,
        disabledForegroundColor: Chalk.line,
        side: BorderSide(color: onPressed == null ? Chalk.track : Chalk.line),
      ),
    );
  }
}
