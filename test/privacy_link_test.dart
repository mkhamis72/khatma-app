import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/core/backend/backend_config.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:khatma/features/settings/settings_screen.dart';
import 'package:khatma/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_auth.dart';

void main() {
  testWidgets('settings links to the privacy policy and the user guide', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await AppSettings.load();
    final opened = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsScreen(
          settings: settings,
          auth: FakeAuthService(signedInAs: 'محمد'),
          openUrl: (url) async => opened.add(url),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('سياسة الخصوصية'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('سياسة الخصوصية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سياسة الخصوصية'));
    expect(opened, [Uri.parse(BackendConfig.privacyUrl)]);
    await tester.tap(find.text('دليل الاستخدام'));
    expect(opened.last, Uri.parse(BackendConfig.guideUrl));
    expect(
      BackendConfig.guideUrl,
      'https://mkhamis72.github.io/khatma-app/guide.pdf',
    );
    expect(
      BackendConfig.privacyUrl,
      'https://mkhamis72.github.io/khatma-app/privacy.html',
    );
  });
}
