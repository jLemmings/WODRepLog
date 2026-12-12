import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'l10n/app_localizations.dart';
import 'theme.dart';
import 'ui/home_shell.dart';

class WodRepLogApp extends StatelessWidget {
  const WodRepLogApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      dependencies: dependencies,
      child: ListenableBuilder(
        listenable: dependencies.settings,
        builder: (context, _) {
          final languageCode = dependencies.settings.languageCode;
          return MaterialApp(
            onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
            locale: languageCode == null ? null : Locale(languageCode),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.theme,
            themeMode: ThemeMode.light,
            home: const HomeShell(),
          );
        },
      ),
    );
  }
}
