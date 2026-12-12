import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../settings/settings_screen.dart';
import 'widgets.dart';

/// Logo, wordmark and the settings button above every tab.
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppHeader({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Chalk.ground,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 72,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Image.asset(
                  'assets/icon/app_icon.png',
                  width: 30,
                  height: 30,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'WODREPLOG',
                    style: Chalk.headline(22).copyWith(letterSpacing: 2),
                  ),
                ),
                CircleIconButton(
                  icon: Icons.tune_rounded,
                  tooltip: AppLocalizations.of(context).settings,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const SettingsScreen(),
                    ),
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
