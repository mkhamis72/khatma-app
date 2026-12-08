import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/app_services.dart';
import 'package:khatma/core/adhkar/adhkar_alerts.dart';
import 'package:khatma/core/adhkar/dhikr.dart';
import 'package:khatma/core/adhkar/hisn_adhkar.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:khatma/features/adhkar/adhkar_screen.dart';
import 'package:khatma/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_auth.dart';
import 'fakes/fake_khatma_repository.dart';

class FakeAdhkarAlerts implements AdhkarAlerts {
  bool allow = true;
  int replaced = 0;
  List<DailyAlert> current = const [];

  @override
  bool get supported => true;

  @override
  Future<bool> requestPermission() async => allow;

  @override
  Future<void> replaceAll(List<DailyAlert> alerts) async {
    replaced++;
    current = alerts;
  }
}

void main() {
  late AppSettings settings;
  late FakeAdhkarAlerts alerts;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await AppSettings.load();
    alerts = FakeAdhkarAlerts();
  });

  test('the built-in lists are complete and well formed', () {
    final ids = builtInAdhkar.map((d) => d.id).toSet();
    expect(ids, hasLength(builtInAdhkar.length), reason: 'unique ids');
    final morning = builtInAdhkar.where((d) => d.inMorning()).toList();
    final evening = builtInAdhkar.where((d) => d.inEvening()).toList();
    expect(morning.length, greaterThan(20));
    expect(evening.length, greaterThan(20));
    for (final d in builtInAdhkar) {
      expect(d.count, greaterThan(0));
      expect(d.text.trim(), isNotEmpty);
    }
    // Quran text comes from the Mushaf text with its verse marks.
    final kursi = builtInAdhkar.firstWhere((d) => d.id == 'kursi');
    expect(kursi.quran, isTrue);
    expect(kursi.text, endsWith('۝٢٥٥'));
    // Evening wording where it differs.
    final mulk = builtInAdhkar.firstWhere((d) => d.id == 'mulk');
    expect(mulk.textFor(evening: false), startsWith('أَصْبَحْنَا'));
    expect(mulk.textFor(evening: true), startsWith('أَمْسَيْنَا'));
  });

  test('custom adhkar are saved on the phone', () async {
    settings.customAdhkar = const [
      CustomDhikr(
        id: '1',
        text: 'سبحان الله',
        count: 33,
        slot: DhikrSlot.custom,
        minutes: 21 * 60,
        remind: true,
      ),
    ];
    final again = await AppSettings.load();
    final d = again.customAdhkar.single;
    expect(d.text, 'سبحان الله');
    expect(d.count, 33);
    expect(d.slot, DhikrSlot.custom);
    expect(d.minutes, 21 * 60);
    expect(d.remind, isTrue);
  });

  test('reminders follow the settings', () async {
    final scheduler = AdhkarAlertScheduler(settings, alerts)..start();
    addTearDown(scheduler.stop);
    await pumpEventQueue();
    expect(alerts.current, isEmpty);
    settings.morningAdhkarAt = 7 * 60;
    settings.customAdhkar = const [
      CustomDhikr(
        id: '1',
        text: 'لا حول ولا قوة إلا بالله',
        count: 10,
        slot: DhikrSlot.custom,
        minutes: 13 * 60,
        remind: true,
      ),
      CustomDhikr(id: '2', text: 'x', count: 1, slot: DhikrSlot.evening),
    ];
    await pumpEventQueue();
    expect(alerts.current.map((a) => a.minutes), [7 * 60, 13 * 60]);
    expect(alerts.current.last.body, 'لا حول ولا قوة إلا بالله');
    final count = alerts.replaced;
    settings.nightMode = true;
    await pumpEventQueue();
    expect(alerts.replaced, count, reason: 'unrelated change');
  });

  group('screen', () {
    Finder list(String key) => find.descendant(
      of: find.byKey(PageStorageKey(key)),
      matching: find.byType(Scrollable),
    );

    Future<void> pump(WidgetTester tester, {int hour = 8}) async {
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
          home: AdhkarScreen(
            clock: () => DateTime(2026, 12, 8, hour),
            services: AppServices(
              settings: settings,
              auth: FakeAuthService(signedInAs: 'محمد'),
              khatmas: FakeKhatmaRepository(),
              adhkarAlerts: alerts,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('morning opens first and tapping counts down', (tester) async {
      await pump(tester);
      expect(find.text('ذكّرني بأذكار الصباح'), findsOneWidget);
      final card = find.byKey(const ValueKey('m:ikhlas'));
      await tester.scrollUntilVisible(card, 300, scrollable: list('m:'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: card, matching: find.text('٣')),
        findsOneWidget,
      );
      for (var i = 0; i < 3; i++) {
        await tester.tap(card);
        await tester.pump();
      }
      expect(
        find.descendant(of: card, matching: find.text('تم ✓')),
        findsOneWidget,
      );
    });

    testWidgets('the counter shows progress and a mistaken tap can be undone', (
      tester,
    ) async {
      await pump(tester);
      final card = find.byKey(const ValueKey('m:ikhlas'));
      await tester.scrollUntilVisible(card, 300, scrollable: list('m:'));
      await tester.pumpAndSettle();
      Finder inCard(String t) =>
          find.descendant(of: card, matching: find.text(t));
      expect(inCard('ارجع مرة'), findsNothing);

      await tester.tap(card);
      await tester.pump();
      expect(inCard('قلته ١ من ٣'), findsOneWidget);
      expect(inCard('٢'), findsOneWidget);
      await tester.tap(inCard('ارجع مرة'));
      await tester.pump();
      expect(inCard('٣'), findsOneWidget);
      expect(inCard('ارجع مرة'), findsNothing);

      for (var i = 0; i < 3; i++) {
        await tester.tap(card);
        await tester.pump();
      }
      expect(inCard('تم ✓'), findsOneWidget);
      expect(inCard('قلته ٣ من ٣'), findsOneWidget);
      await tester.ensureVisible(inCard('لم يتم'));
      await tester.pumpAndSettle();
      await tester.tap(inCard('لم يتم'));
      await tester.pump();
      expect(inCard('تم ✓'), findsNothing);
      expect(inCard('٣'), findsOneWidget);
    });

    testWidgets('a repeated dhikr can be marked done all at once', (
      tester,
    ) async {
      await pump(tester);
      final card = find.byKey(const ValueKey('m:ikhlas'));
      await tester.scrollUntilVisible(card, 300, scrollable: list('m:'));
      await tester.pumpAndSettle();
      Finder inCard(String t) =>
          find.descendant(of: card, matching: find.text(t));
      await tester.tap(card);
      await tester.pump();
      await tester.ensureVisible(inCard('تم'));
      await tester.pumpAndSettle();
      await tester.tap(inCard('تم'));
      await tester.pump();
      expect(inCard('تم ✓'), findsOneWidget);
      expect(inCard('قلته ٣ من ٣'), findsOneWidget);
      expect(inCard('تم'), findsNothing);
    });

    testWidgets('a once-only dhikr can be marked not done', (tester) async {
      await pump(tester);
      final once = builtInAdhkar.firstWhere(
        (d) => d.inMorning() && d.count == 1,
      );
      final card = find.byKey(ValueKey('m:${once.id}'));
      await tester.scrollUntilVisible(card, 300, scrollable: list('m:'));
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pump();
      Finder inCard(String t) =>
          find.descendant(of: card, matching: find.text(t));
      expect(inCard('تم ✓'), findsOneWidget);
      await tester.ensureVisible(inCard('لم يتم'));
      await tester.pumpAndSettle();
      await tester.tap(inCard('لم يتم'));
      await tester.pump();
      expect(inCard('تم ✓'), findsNothing);
      expect(inCard('١'), findsOneWidget);
    });

    testWidgets('evening opens first in the evening', (tester) async {
      await pump(tester, hour: 18);
      expect(find.text('ذكّرني بأذكار المساء'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('أَمْسَيْنَا وَأَمْسَى'),
        300,
        scrollable: list('e:'),
      );
      expect(find.textContaining('أَمْسَيْنَا وَأَمْسَى'), findsWidgets);
    });

    testWidgets('morning reminder can be turned on', (tester) async {
      await pump(tester);
      await tester.tap(find.text('ذكّرني بأذكار الصباح'));
      await tester.pumpAndSettle();
      expect(settings.morningAdhkarAt, AppSettings.defaultMorningAdhkar);
      expect(find.textContaining('كل يوم الساعة'), findsOneWidget);
    });

    testWidgets('add, edit and delete my own dhikr', (tester) async {
      await pump(tester);
      await tester.tap(find.text('أذكاري'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أضف ذكر'));
      await tester.pumpAndSettle();

      // Saving with no text shows why.
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(find.text('اكتب نص الذكر'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'سبحان الله وبحمده');
      await tester.tap(find.byKey(const Key('countPlus')));
      await tester.tap(find.byKey(const Key('countPlus')));
      await tester.pump();
      expect(find.text('٣'), findsOneWidget);
      await tester.tap(find.text('في وقت أحدده'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ذكّرني في الوقت ده كل يوم'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('حفظ'));
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();

      final saved = settings.customAdhkar.single;
      expect(saved.text, 'سبحان الله وبحمده');
      expect(saved.count, 3);
      expect(saved.slot, DhikrSlot.custom);
      expect(saved.minutes, 12 * 60);
      expect(saved.remind, isTrue);
      expect(find.text('سبحان الله وبحمده'), findsOneWidget);

      // Edit: move it to the evening list.
      await tester.tap(find.byTooltip('تعديل الذكر'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('مع أذكار المساء'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(settings.customAdhkar.single.slot, DhikrSlot.evening);
      expect(settings.customAdhkar.single.remind, isFalse);

      // It now shows in the evening list too.
      await tester.tap(find.text('أذكار المساء'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('سبحان الله وبحمده'),
        300,
        scrollable: list('e:'),
      );
      expect(find.text('سبحان الله وبحمده'), findsOneWidget);

      // Delete.
      await tester.tap(find.text('أذكاري'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('تعديل الذكر'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('احذف الذكر'));
      await tester.tap(find.text('احذف الذكر'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أيوه'));
      await tester.pumpAndSettle();
      expect(settings.customAdhkar, isEmpty);
      expect(find.textContaining('لسه ما ضفتش أذكار'), findsOneWidget);
    });
  });
}
