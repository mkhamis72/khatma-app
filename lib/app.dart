import 'package:material_ui/material_ui.dart';

import 'app_services.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/welcome_screen.dart';
import 'features/home/home_screen.dart';
import 'l10n/app_localizations.dart';

class KhatmaApp extends StatelessWidget {
  const KhatmaApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final settings = services.settings;
    final auth = services.auth;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => MaterialApp(
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        debugShowCheckedModeBanner: false,
        // Arabic first. English is ready in the ARB files for later.
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: settings.nightMode ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) {
          final media = MediaQuery.of(context);
          // The app's own size setting multiplies the phone's setting.
          final scale = media.textScaler.scale(1) * settings.fontSize.scale;
          return MediaQuery(
            data: media.copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          );
        },
        home: ListenableBuilder(
          listenable: auth,
          builder: (context, _) => auth.isSignedIn
              ? HomeScreen(services: services)
              : WelcomeScreen(auth: auth),
        ),
      ),
    );
  }
}
