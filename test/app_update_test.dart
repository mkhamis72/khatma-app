import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/app_services.dart';
import 'package:khatma/core/backend/backend_config.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:khatma/core/update/app_update.dart';
import 'package:khatma/features/home/home_screen.dart';
import 'package:khatma/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_auth.dart';
import 'fakes/fake_khatma_repository.dart';

class _Latest implements UpdateSource {
  const _Latest(this.build);
  final int? build;
  @override
  Future<int?> latestBuild() async => build;
}

void main() {
  test('reads the newest APK build from the latest release', () {
    expect(
      latestFromRelease({
        'name': 'أحدث نسخة تجريبية (108)',
        'assets': [
          {'name': 'khatma-108.aab'},
          {'name': 'khatma.apk'},
          {'name': 'khatma-108.apk'},
        ],
      }),
      108,
    );
    expect(latestFromRelease({'assets': []}), isNull);
    expect(latestFromRelease('oops'), isNull);
  });

  test('only newer builds count, and never for local builds', () {
    expect(updateAvailable(109, current: 108), isTrue);
    expect(updateAvailable(108, current: 108), isFalse);
    expect(updateAvailable(null, current: 108), isFalse);
    expect(updateAvailable(200, current: 0), isFalse);
  });

  Future<List<Uri>> pumpHome(
    WidgetTester tester, {
    required int? latest,
    required int current,
  }) async {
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
        home: HomeScreen(
          services: AppServices(
            settings: settings,
            auth: FakeAuthService(signedInAs: 'محمد'),
            khatmas: FakeKhatmaRepository(),
            updates: _Latest(latest),
          ),
          thisBuild: current,
          openUrl: (u) async => opened.add(u),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return opened;
  }

  testWidgets('home offers a newer version and opens the download page', (
    tester,
  ) async {
    final opened = await pumpHome(tester, latest: 110, current: 108);
    expect(find.text('في نسخة جديدة من التطبيق'), findsOneWidget);
    await tester.tap(find.text('حدّث دلوقتي'));
    expect(opened, [Uri.parse(BackendConfig.androidUrl)]);
    await tester.tap(find.text('بعدين'));
    await tester.pumpAndSettle();
    expect(find.text('في نسخة جديدة من التطبيق'), findsNothing);
  });

  testWidgets('no update card when up to date', (tester) async {
    await pumpHome(tester, latest: 108, current: 108);
    expect(find.text('في نسخة جديدة من التطبيق'), findsNothing);
  });
}
