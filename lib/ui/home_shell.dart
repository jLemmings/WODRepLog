import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import 'common/app_footer.dart';
import 'common/app_header.dart';
import 'common/widgets.dart';
import 'history/history_tab.dart';
import 'qualifiers/qualifiers_tab.dart';
import 'stats/stats_tab.dart';
import 'workout/workout_tab.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  AppTab _tab = AppTab.workout;

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final tabs = [
          AppTab.workout,
          AppTab.history,
          if (settings.showQualifiers) AppTab.qualifiers,
          if (settings.showStats) AppTab.stats,
        ];
        // Falls back to the first tab if the current one was turned off.
        final active = tabs.contains(_tab) ? _tab : tabs.first;
        return Scaffold(
          appBar: const AppHeader(),
          body: AppBackground(
            child: SafeArea(
              child: IndexedStack(
                index: tabs.indexOf(active),
                children: [
                  for (final tab in tabs)
                    switch (tab) {
                      AppTab.workout => const WorkoutTab(),
                      AppTab.history => const HistoryTab(),
                      AppTab.qualifiers => const QualifiersTab(),
                      AppTab.stats => const StatsTab(),
                    },
                ],
              ),
            ),
          ),
          bottomNavigationBar: AppFooter(
            tabs: tabs,
            activeTab: active,
            onSelected: (tab) => setState(() => _tab = tab),
          ),
        );
      },
    );
  }
}
