import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/app.dart';
import 'package:khatma/app_services.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:khatma/data/auth_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_auth.dart';
import 'fakes/fake_khatma_repository.dart';

void main() {
  late AppSettings settings;
  late FakeAuthService auth;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await AppSettings.load();
    auth = FakeAuthService(signedInAs: 'محمد');
  });

  testWidgets('home screen is Arabic and right-to-left', (tester) async {
    await tester.pumpWidget(
      KhatmaApp(
        services: AppServices(
          settings: settings,
          auth: auth,
          khatmas: FakeKhatmaRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ختمة جماعية'), findsOneWidget);
    final dir = Directionality.of(tester.element(find.text('ختمة جماعية')));
    expect(dir, TextDirection.rtl);
  });

  testWidgets('night mode and font size are saved', (tester) async {
    await tester.pumpWidget(
      KhatmaApp(
        services: AppServices(
          settings: settings,
          auth: auth,
          khatmas: FakeKhatmaRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('الإعدادات'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الوضع الليلي'));
    await tester.ensureVisible(find.text('الأكبر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الأكبر'));
    await tester.pumpAndSettle();

    expect(settings.nightMode, isTrue);
    expect(settings.fontSize, FontSize.largest);
    final reloaded = await AppSettings.load();
    expect(reloaded.nightMode, isTrue);
    expect(reloaded.fontSize, FontSize.largest);
  });

  testWidgets('quarter index opens', (tester) async {
    await tester.pumpWidget(
      KhatmaApp(
        services: AppServices(
          settings: settings,
          auth: auth,
          khatmas: FakeKhatmaRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('فهرس الأجزاء والأرباع'));
    await tester.pumpAndSettle();
    expect(find.text('الجزء ١'), findsOneWidget);
  });

  testWidgets('new user signs in with just a name', (tester) async {
    auth = FakeAuthService();
    await tester.pumpWidget(
      KhatmaApp(
        services: AppServices(
          settings: settings,
          auth: auth,
          khatmas: FakeKhatmaRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('يلا نبدأ'));
    await tester.pumpAndSettle();
    expect(find.text('اكتب اسمك الأول'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  أم أحمد ');
    await tester.tap(find.text('يلا نبدأ'));
    await tester.pumpAndSettle();
    expect(find.text('السلام عليكم يا أم أحمد'), findsOneWidget);
  });

  testWidgets('sign in with an email code', (tester) async {
    auth = FakeAuthService(emailAvailable: true);
    await tester.pumpWidget(
      KhatmaApp(
        services: AppServices(
          settings: settings,
          auth: auth,
          khatmas: FakeKhatmaRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('ادخل بالإيميل'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'not an email');
    await tester.tap(find.text('ابعتلي الكود'));
    await tester.pumpAndSettle();
    expect(find.text('الإيميل ده مش مظبوط'), findsOneWidget);

    await tester.enterText(find.byType(TextField), ' masry@example.com ');
    await tester.tap(find.text('ابعتلي الكود'));
    await tester.pump();
    expect(auth.sentCodes, ['masry@example.com']);
    expect(find.textContaining('masry@example.com'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '000000');
    await tester.tap(find.text('ادخل'));
    await tester.pump();
    expect(find.textContaining('الكود مش مظبوط'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('ادخل'));
    await tester.pump();
    expect(find.text('اسمك إيه؟'), findsOneWidget); // new account: ask a name
    await tester.enterText(find.byType(TextField), 'مصري العربي');
    await tester.tap(find.text('يلا نبدأ'));
    await tester.pumpAndSettle(const Duration(seconds: 61));
    expect(find.text('السلام عليكم يا مصري العربي'), findsOneWidget);
  });

  testWidgets('sign-in failure shows a clear message', (tester) async {
    auth = FakeAuthService()..failNext = true;
    await tester.pumpWidget(
      KhatmaApp(
        services: AppServices(
          settings: settings,
          auth: auth,
          khatmas: FakeKhatmaRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'سعاد');
    await tester.tap(find.text('يلا نبدأ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('مشكلة في الاتصال'), findsOneWidget);
  });

  testWidgets('name can be edited from settings', (tester) async {
    await tester.pumpWidget(
      KhatmaApp(
        services: AppServices(
          settings: settings,
          auth: auth,
          khatmas: FakeKhatmaRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('الإعدادات'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اسمك'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'محمد خميس');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(auth.displayName, 'محمد خميس');
    expect(find.text('محمد خميس'), findsOneWidget);
  });

  testWidgets('Google sign-in from the welcome screen', (tester) async {
    auth = FakeAuthService(googleAvailable: true);
    await tester.pumpWidget(
      KhatmaApp(
        services: AppServices(
          settings: settings,
          auth: auth,
          khatmas: FakeKhatmaRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ادخل بحساب جوجل'));
    await tester.pumpAndSettle();
    expect(auth.email, 'test@example.com');
    expect(find.text('ختمة جماعية'), findsOneWidget);
  });

  testWidgets('guest links Google from settings, then can sign out', (
    tester,
  ) async {
    auth = FakeAuthService(signedInAs: 'محمد', googleAvailable: true);
    await tester.pumpWidget(
      KhatmaApp(
        services: AppServices(
          settings: settings,
          auth: auth,
          khatmas: FakeKhatmaRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('الإعدادات'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    expect(find.text('تسجيل الخروج'), findsNothing);

    await tester.tap(find.text('احفظ حسابك بجوجل'));
    await tester.pumpAndSettle();
    expect(find.text('تمام! حسابك اتربط بجوجل'), findsOneWidget);
    expect(auth.displayName, 'محمد');

    await tester.tap(find.text('تسجيل الخروج'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أيوه'));
    await tester.pumpAndSettle();
    expect(find.text('يلا نبدأ'), findsOneWidget);
  });

  testWidgets('linking a Google account that is already used explains why', (
    tester,
  ) async {
    auth = FakeAuthService(signedInAs: 'محمد', googleAvailable: true)
      ..googleResult = GoogleResult.alreadyUsed;
    await tester.pumpWidget(
      KhatmaApp(
        services: AppServices(
          settings: settings,
          auth: auth,
          khatmas: FakeKhatmaRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('الإعدادات'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('احفظ حسابك بجوجل'));
    await tester.pumpAndSettle();
    expect(find.textContaining('متسجّل بيه قبل كده'), findsOneWidget);
    expect(auth.isGuest, isTrue);
  });
}
