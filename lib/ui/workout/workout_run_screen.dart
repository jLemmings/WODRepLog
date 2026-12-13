import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../application/workout_session_controller.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../common/widgets.dart';
import '../qualifiers/qualifier_session.dart';
import 'result_sheet.dart';
import 'session_widgets.dart';
import 'workout_labels.dart';

class WorkoutRunScreen extends StatefulWidget {
  const WorkoutRunScreen({super.key, required this.setup});

  final SessionSetup setup;

  @override
  State<WorkoutRunScreen> createState() => _WorkoutRunScreenState();
}

class _WorkoutRunScreenState extends State<WorkoutRunScreen>
    with WidgetsBindingObserver {
  WorkoutSessionController? _controller;
  late AppDependencies _deps;
  bool _resultSaved = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _deps = AppScope.of(context);
    if (_controller != null) return;
    final cuePlayer = _deps.cuePlayer;
    _controller = WorkoutSessionController(
      configuration: widget.setup.configuration,
      countdownSeconds: widget.setup.countdownSeconds,
      clock: _deps.sessionClock?.call(),
      onCue: (cue) => unawaited(cuePlayer.play(cue)),
    )..start();
    unawaited(_deps.wakelock.enable());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Timers may be throttled in the background; catch up immediately.
    if (state == AppLifecycleState.resumed) _controller?.update();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_deps.wakelock.disable());
    unawaited(_deps.cuePlayer.stop());
    _controller?.dispose();
    super.dispose();
  }

  void _restart() {
    _resultSaved = false;
    _controller!
      ..reset()
      ..start();
  }

  Future<void> _saveResult() async {
    if (widget.setup.qualifier != null) {
      final saved = await saveQualifierAttempt(
        context,
        setup: widget.setup,
        controller: _controller!,
      );
      if (saved && mounted) setState(() => _resultSaved = true);
      return;
    }
    final l10n = AppLocalizations.of(context);
    final workouts = _deps.workouts;
    final result = await showResultSheet(
      context,
      resultFromSession(setup: widget.setup, controller: _controller!),
    );
    if (result == null) return;
    await workouts.saveResult(result);
    if (!mounted) return;
    setState(() => _resultSaved = true);
    showMessage(context, l10n.resultSaved);
  }

  Future<bool> _confirmLeave() async {
    final controller = _controller!;
    if (!controller.isActive) return true;
    final l10n = AppLocalizations.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.leaveWorkoutConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.leave),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final config = widget.setup.configuration;
    final l10n = AppLocalizations.of(context);
    final title = config == null
        ? widget.setup.name
        : '${widget.setup.name} · ${describeConfiguration(l10n, config)}';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmLeave()) navigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 72,
          leadingWidth: 72,
          centerTitle: true,
          leading: Padding(
            padding: const EdgeInsets.only(left: 24),
            child: CircleIconButton(
              icon: Icons.close_rounded,
              tooltip: l10n.leave,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          title: Text(
            title.toUpperCase(),
            style: Chalk.label.copyWith(color: Chalk.ink),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The clock is centered in the free space and grows with
                  // it (tablets); the score controls sit just above Pause and
                  // End, within thumb reach. Scrolls when there is no room.
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => CustomScrollView(
                        slivers: [
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: Center(
                                    child: SessionDisplay(
                                      controller: controller,
                                      digitsHeight: (constraints.maxHeight * 0.3)
                                          .clamp(140.0, 320.0),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 32),
                                ScoreControls(controller: controller),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildControls(context, controller),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildControls(
    BuildContext context,
    WorkoutSessionController controller,
  ) {
    final l10n = AppLocalizations.of(context);
    final status = controller.status;
    final quiet = OutlinedButton.styleFrom(
      foregroundColor: Chalk.muted,
      side: const BorderSide(color: Chalk.line),
    );

    if (status == SessionStatus.finished) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _restart,
              icon: const Icon(Icons.replay_rounded),
              label: Text(l10n.restart),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: widget.setup.configuration != null && !_resultSaved
                ? FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: _saveResult,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(l10n.saveResult),
                  )
                : FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(l10n.done),
                  ),
          ),
        ],
      );
    }

    if (status == SessionStatus.countdown) {
      return OutlinedButton.icon(
        style: quiet,
        onPressed: _restart,
        icon: const Icon(Icons.restart_alt_rounded),
        label: Text(l10n.reset),
      );
    }

    final paused = status == SessionStatus.paused;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: paused ? controller.resume : controller.pause,
            icon: Icon(paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
            label: Text(paused ? l10n.resume : l10n.pause),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            style: quiet,
            onPressed: controller.finish,
            icon: const Icon(Icons.stop_rounded),
            label: Text(l10n.endWorkout),
          ),
        ),
      ],
    );
  }
}
