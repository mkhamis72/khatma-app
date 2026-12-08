import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/core/duas/dua.dart';
import 'package:khatma/core/duas/hisn_duas.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:khatma/features/duas/duas_screen.dart';
import 'package:khatma/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await AppSettings.load();
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: DuasScreen(settings: settings),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('my duas are saved on the phone', () async {
    settings.customDuas = const [
      CustomDua(id: '1', text: 'اللهم اشف أمي', title: 'لأمي'),
    ];
    final again = await AppSettings.load();
    expect(again.customDuas.single.text, 'اللهم اشف أمي');
    expect(again.customDuas.single.title, 'لأمي');
  });

  testWidgets('add, edit and delete my own dua', (tester) async {
    await pump(tester);
    await tester.tap(find.text('أدعيتي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أضف دعاء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('اكتب نص الدعاء'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'لأمي');
    await tester.enterText(find.byType(TextField).at(1), 'اللهم اشف أمي');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('اللهم اشف أمي'), findsOneWidget);
    expect(find.text('لأمي'), findsOneWidget);

    await tester.tap(find.byTooltip('تعديل الدعاء'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'اللهم اشف أمي وأبي');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('اللهم اشف أمي وأبي'), findsOneWidget);
    expect(settings.customDuas, hasLength(1));

    await tester.tap(find.byTooltip('تعديل الدعاء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('احذف الدعاء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أيوه'));
    await tester.pumpAndSettle();
    expect(settings.customDuas, isEmpty);
    expect(find.textContaining('لسه ما ضفتش أدعية'), findsOneWidget);
  });
  test('every occasion has duas with a source', () {
    final ids = builtInDuas.map((c) => c.id).toSet();
    expect(ids, hasLength(builtInDuas.length));
    expect(builtInDuas.length, greaterThan(15));
    for (final c in builtInDuas) {
      expect(c.duas, isNotEmpty, reason: c.id);
      for (final d in c.duas) {
        expect(d.text.trim(), isNotEmpty);
        if (c.id != 'sunnah') expect(d.source.trim(), isNotEmpty);
        expect(d.count, greaterThan(0));
      }
    }
    // Quran duas come from the Mushaf text.
    final quran = builtInDuas.firstWhere((c) => c.id == 'quran');
    expect(quran.duas, hasLength(42));
    expect(quran.duas.every((d) => d.quran), isTrue);
    expect(quran.duas.first.text, endsWith('۝١٢٧'));
    expect(quran.duas.first.source, '(البقرة ١٢٧)');
    // Mohamed's Sunnah list, without the ones already in the app.
    final sunnah = builtInDuas.firstWhere((c) => c.id == 'sunnah');
    expect(sunnah.duas, hasLength(49));
    // Only the deceased have a woman's wording.
    expect(builtInDuas.where((c) => c.hasFemaleForms).map((c) => c.id), [
      'deceased',
    ]);
  });

  testWidgets('open an occasion and read its duas', (tester) async {
    await pump(tester);
    await tester.tap(find.text('دخول الخلاء والخروج منه'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('مِنَ الْخُبُثِ وَالْخَبَائِثِ'),
      findsOneWidget,
    );
    expect(find.text('غُفْرَانَكَ.'), findsOneWidget);
    expect(find.text('للمتوفاة'), findsNothing);
  });

  testWidgets('dua for the deceased switches to the female wording', (
    tester,
  ) async {
    await pump(tester);
    await tester.scrollUntilVisible(
      find.text('الدعاء للمتوفى'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الدعاء للمتوفى'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ'),
      findsOneWidget,
    );

    await tester.tap(find.text('للمتوفاة'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ'),
      findsNothing,
    );
    expect(
      find.textContaining('اللَّهُمَّ اغْفِرْ لَهَا وَارْحَمْهَا'),
      findsOneWidget,
    );
  });
}
