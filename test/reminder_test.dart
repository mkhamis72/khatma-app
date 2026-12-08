import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/app.dart';
import 'package:khatma/app_services.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_auth.dart';
import 'fakes/fake_khatma_repository.dart';
import 'fakes/fake_reminders.dart';

void main() {
  late AppSettings settings;
  late FakeReminders reminders;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await AppSettings.load();
    reminders = FakeReminders();
  });

  Future<void> openSettings(WidgetTester tester) async {
    await tester.pumpWidget(
      KhatmaApp(
        services: AppServices(
          settings: settings,
          auth: FakeAuthService(signedInAs: 'محمد'),
          khatmas: FakeKhatmaRepository(),
          reminders: reminders,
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
  }

  testWidgets('turning the reminder on schedules it at 8 PM', (tester) async {
    await openSettings(tester);
    expect(find.text('ميعاد التذكير'), findsNothing);

    await tester.tap(find.text('تذكير يومي بالقراية'));
    await tester.pumpAndSettle();

    expect(reminders.scheduled, (20, 0));
    expect(settings.reminderMinutes, 20 * 60);
    expect(find.text('ميعاد التذكير'), findsOneWidget);
    expect((await AppSettings.load()).reminderMinutes, 20 * 60);

    await tester.tap(find.text('تذكير يومي بالقراية'));
    await tester.pumpAndSettle();

    expect(reminders.scheduled, isNull);
    expect(settings.reminderMinutes, isNull);
    expect(find.text('ميعاد التذكير'), findsNothing);
  });

  testWidgets('stays off when notifications are not allowed', (tester) async {
    reminders.allowed = false;
    await openSettings(tester);

    await tester.tap(find.text('تذكير يومي بالقراية'));
    await tester.pumpAndSettle();

    expect(reminders.scheduled, isNull);
    expect(settings.reminderMinutes, isNull);
    expect(find.textContaining('الإشعارات مقفولة'), findsOneWidget);
  });

  testWidgets('hidden where reminders are not supported', (tester) async {
    await tester.pumpWidget(
      KhatmaApp(
        services: AppServices(
          settings: settings,
          auth: FakeAuthService(signedInAs: 'محمد'),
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

    expect(find.text('تذكير يومي بالقراية'), findsNothing);
  });
}
