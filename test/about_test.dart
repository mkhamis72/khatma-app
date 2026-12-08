import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/core/backend/backend_config.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:khatma/features/about/about_screen.dart';
import 'package:khatma/features/settings/settings_screen.dart';
import 'package:khatma/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_auth.dart';

void main() {
  testWidgets('about shows the dua, sources, guide and privacy policy', (
    tester,
  ) async {
    final opened = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: AboutScreen(openUrl: (url) async => opened.add(url)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('خَالِصًا لِوَجْهِهِ'), findsOneWidget);
    expect(AboutScreen.duaOpening, contains('لِي وَلِوَالِدَيَّ'));
    expect(AboutScreen.verse, endsWith('۝١٠'));
    for (final title in [
      'مصدر المصحف',
      'الأذكار والأدعية',
      'مواقيت الصلاة والقبلة',
    ]) {
      await tester.scrollUntilVisible(
        find.text(title),
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    expect(find.textContaining('PrayTimes.org'), findsOneWidget);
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

  testWidgets('settings no longer lists the sources or privacy policy', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await AppSettings.load();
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
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('احذف حسابي'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('سياسة الخصوصية'), findsNothing);
    expect(find.text('مصدر المصحف'), findsNothing);
  });

  testWidgets('delete account asks twice, then deletes', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await AppSettings.load();
    final auth = FakeAuthService(signedInAs: 'محمد');
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsScreen(settings: settings, auth: auth),
      ),
    );
    await tester.pumpAndSettle();
    final delete = find.text('احذف حسابي');
    await tester.scrollUntilVisible(
      delete,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(delete);
    await tester.pumpAndSettle();

    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(auth.deleted, isFalse);

    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.text('أيوه'));
    await tester.pumpAndSettle();
    expect(find.textContaining('مينفعش ترجع'), findsOneWidget);
    await tester.tap(find.text('أيوه'));
    await tester.pumpAndSettle();
    expect(auth.deleted, isTrue);
    expect(auth.isSignedIn, isFalse);
  });
}
