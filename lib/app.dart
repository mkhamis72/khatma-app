import 'package:material_ui/material_ui.dart';

import 'core/settings/app_settings.dart';
import 'core/theme/app_theme.dart';
import 'data/auth_service.dart';
import 'features/auth/welcome_screen.dart';
import 'features/home/home_screen.dart';
import 'l10n/app_localizations.dart';

class KhatmaApp extends StatelessWidget {
  const KhatmaApp({super.key, required this.settings, required this.auth});

  final AppSettings settings;
  final AuthService auth;

  @override
  Widget build(BuildContext context) {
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
              ? HomeScreen(settings: settings, auth: auth)
              : WelcomeScreen(auth: auth),
        ),
      ),
    );
  }
}
