import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme.dart';

enum AppTab { workout, history, qualifiers, stats }

/// Text tabs with an orange bar over the active one.
class AppFooter extends StatelessWidget {
  const AppFooter({
    super.key,
    required this.tabs,
    required this.activeTab,
    required this.onSelected,
  });

  /// The tabs to show, in order.
  final List<AppTab> tabs;
  final AppTab activeTab;
  final ValueChanged<AppTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String label(AppTab tab) => switch (tab) {
      AppTab.workout => l10n.tabWorkout,
      AppTab.history => l10n.tabHistory,
      AppTab.qualifiers => l10n.tabQualifiers,
      AppTab.stats => l10n.tabStats,
    };

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Chalk.ground,
        border: Border(top: BorderSide(color: Chalk.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                for (final tab in tabs)
                  Expanded(
                    child: _FooterTab(
                      label: label(tab),
                      isActive: tab == activeTab,
                      onTap: () => onSelected(tab),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FooterTab extends StatelessWidget {
  const _FooterTab({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: isActive,
      button: true,
      child: InkWell(
        onTap: isActive ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: isActive ? Chalk.accent : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              color: isActive ? Chalk.ink : Chalk.muted,
            ),
          ),
        ),
      ),
    );
  }
}
