import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/app.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await AppSettings.load();
  });

  testWidgets('home screen is Arabic and right-to-left', (tester) async {
    await tester.pumpWidget(KhatmaApp(settings: settings));
    await tester.pumpAndSettle();

    expect(find.text('ختمة جماعية'), findsOneWidget);
    final dir = Directionality.of(tester.element(find.text('ختمة جماعية')));
    expect(dir, TextDirection.rtl);
  });

  testWidgets('night mode and font size are saved', (tester) async {
    await tester.pumpWidget(KhatmaApp(settings: settings));
    await tester.pumpAndSettle();

    await tester.tap(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الوضع الليلي'));
    await tester.tap(find.text('الأكبر'));
    await tester.pumpAndSettle();

    expect(settings.nightMode, isTrue);
    expect(settings.fontSize, FontSize.largest);
    final reloaded = await AppSettings.load();
    expect(reloaded.nightMode, isTrue);
    expect(reloaded.fontSize, FontSize.largest);
  });

  testWidgets('quarter index opens', (tester) async {
    await tester.pumpWidget(KhatmaApp(settings: settings));
    await tester.pumpAndSettle();
    await tester.tap(find.text('فهرس الأجزاء والأرباع'));
    await tester.pumpAndSettle();
    expect(find.text('الجزء ١'), findsOneWidget);
  });
}
