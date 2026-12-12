import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../domain/strength_tools.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../common/widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

/// Version passed by `flutter build --build-name`, used when the platform
/// cannot report one.
const _buildName = String.fromEnvironment('FLUTTER_BUILD_NAME');
const _buildNumber = String.fromEnvironment('FLUTTER_BUILD_NUMBER');

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _athlete;
  bool _initialized = false;
  bool _busy = false;
  String? _version;

  String get _versionText {
    if (_version != null) return _version!;
    if (_buildName.isEmpty) return '–';
    return _buildNumber.isEmpty ? _buildName : '$_buildName+$_buildNumber';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final deps = AppScope.of(context);
    _athlete = TextEditingController(text: deps.settings.athleteName);
    deps.appInfo.versionName().then((value) {
      if (mounted && value != null && value.isNotEmpty) {
        setState(() => _version = value);
      }
    });
  }

  @override
  void dispose() {
    _athlete.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    final l10n = AppLocalizations.of(context);
    final transfer = AppScope.of(context).dataTransfer;
    setState(() => _busy = true);
    try {
      await transfer.shareExport();
    } catch (error) {
      if (mounted) showMessage(context, l10n.exportFailed('$error'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final l10n = AppLocalizations.of(context);
    final transfer = AppScope.of(context).dataTransfer;
    setState(() => _busy = true);
    try {
      final summary = await transfer.pickAndImport();
      if (summary != null && mounted) {
        showMessage(
          context,
          l10n.importSummary(
            summary.lifts,
            summary.workouts,
            summary.qualifiers,
            summary.skipped,
          ),
        );
      }
    } on FormatException {
      if (mounted) showMessage(context, l10n.importUnrecognized);
    } catch (error) {
      if (mounted) showMessage(context, l10n.importFailed('$error'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = AppScope.of(context).settings;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings.toUpperCase())),
      body: AppBackground(
        child: ListenableBuilder(
          listenable: settings,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PanelTitle(l10n.profile),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _athlete,
                      textCapitalization: TextCapitalization.words,
                      decoration: appInputDecoration(
                        label: l10n.athleteName,
                        hint: l10n.athleteNameHint,
                      ),
                      onChanged: settings.setAthleteName,
                    ),
                    const SizedBox(height: 16),
                    FieldLabel(text: l10n.preferredLanguage),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: [
                        ButtonSegment(
                          value: 'system',
                          label: Text(l10n.systemLanguage),
                        ),
                        ButtonSegment(
                          value: 'en',
                          label: Text(l10n.englishLanguage),
                        ),
                        ButtonSegment(
                          value: 'de',
                          label: Text(l10n.germanLanguage),
                        ),
                      ],
                      selected: {settings.languageCode ?? 'system'},
                      onSelectionChanged: (value) => settings.setLanguageCode(
                        value.first == 'system' ? null : value.first,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FieldLabel(text: l10n.weightUnit),
                    const SizedBox(height: 8),
                    SegmentedButton<WeightUnit>(
                      segments: [
                        for (final unit in WeightUnit.values)
                          ButtonSegment(value: unit, label: Text(unit.symbol)),
                      ],
                      selected: {settings.weightUnit},
                      onSelectionChanged: (value) =>
                          settings.setWeightUnit(value.first),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PanelTitle(l10n.features),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: settings.showStats,
                      onChanged: settings.setShowStats,
                      title: Text(l10n.showStatsTitle),
                      subtitle: Text(l10n.showStatsSubtitle),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: settings.showQualifiers,
                      onChanged: settings.setShowQualifiers,
                      title: Text(l10n.showQualifiersTitle),
                      subtitle: Text(l10n.showQualifiersSubtitle),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PanelTitle(l10n.backup),
                    const SizedBox(height: 6),
                    Text(
                      l10n.backupDescription,
                      style: TextStyle(color: Chalk.muted),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _busy ? null : _export,
                      icon: const Icon(Icons.ios_share_rounded),
                      label: Text(l10n.exportCsv),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _import,
                      icon: const Icon(Icons.file_open_rounded),
                      label: Text(l10n.importCsv),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PanelTitle(l10n.about),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.info_outline_rounded),
                      title: Text(l10n.appVersion),
                      trailing: Text(
                        _versionText,
                        style: const TextStyle(
                          color: Chalk.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
