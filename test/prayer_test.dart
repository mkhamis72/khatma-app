import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/app_services.dart';
import 'package:khatma/core/location/place.dart';
import 'package:khatma/core/prayer/prayer_alerts.dart';
import 'package:khatma/core/prayer/prayer_times.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:khatma/features/prayer/prayer_screen.dart';
import 'package:khatma/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_auth.dart';
import 'fakes/fake_khatma_repository.dart';
import 'qibla_test.dart' show FakeLocation;

const cairo = Place(
  latitude: 30.0444,
  longitude: 31.2357,
  countryCode: 'EG',
  fromDevice: false,
);

class FakePrayerAlerts implements PrayerAlerts {
  bool allow = true;
  int permissionAsks = 0;
  int cancels = 0;
  List<(Prayer, DateTime)>? scheduled;
  String? sound;
  bool? atTime;
  int? beforeMinutes;
  final previews = <String>[];

  @override
  bool get supported => true;

  @override
  Future<bool> requestPermission() async {
    permissionAsks++;
    return allow;
  }

  @override
  Future<void> schedule(
    List<(Prayer, DateTime)> times, {
    required String sound,
    bool atTime = true,
    int beforeMinutes = 0,
  }) async {
    scheduled = times;
    this.sound = sound;
    this.atTime = atTime;
    this.beforeMinutes = beforeMinutes;
  }

  @override
  Future<void> preview(String sound) async => previews.add(sound);

  @override
  Future<void> cancel() async {
    cancels++;
    scheduled = null;
  }
}

void main() {
  // The tests run in UTC; Cairo is UTC+2 in December.
  final day = DateTime(2026, 12, 8);

  test('Cairo times match the Egyptian authority (within 3 minutes)', () {
    final t = prayerTimesOn(day, cairo, 'egyptian');
    void near(Prayer p, int h, int m) {
      final want = DateTime(2026, 12, 8, h - 2, m);
      expect(
        t[p]!.difference(want).inMinutes.abs(),
        lessThanOrEqualTo(3),
        reason: '$p ${t[p]}',
      );
    }

    near(Prayer.fajr, 5, 7);
    near(Prayer.sunrise, 6, 40);
    near(Prayer.dhuhr, 11, 48);
    near(Prayer.asr, 14, 36);
    near(Prayer.maghrib, 16, 57);
    near(Prayer.isha, 18, 18);
  });

  test('method follows the country unless one is chosen', () {
    expect(prayerMethodFor(cairo, null), 'egyptian');
    expect(prayerMethodFor(cairo, 'ummAlQura'), 'ummAlQura');
    expect(prayerMethodFor(cairo, 'nonsense'), 'egyptian');
    const riyadh = Place(
      latitude: 24.71,
      longitude: 46.68,
      countryCode: 'SA',
      fromDevice: true,
    );
    expect(prayerMethodFor(riyadh, null), 'ummAlQura');
    for (final m in prayerMethodNames.keys) {
      expect(prayerTimesOn(day, cairo, m), hasLength(6), reason: m);
    }
  });

  test('Asr is later where the Hanafi rule is usual', () {
    const lahore = Place(
      latitude: 31.55,
      longitude: 74.34,
      countryCode: 'PK',
      fromDevice: false,
    );
    final asLahore = prayerTimesOn(day, lahore, 'karachi')[Prayer.asr]!;
    final asOther = prayerTimesOn(
      day,
      const Place(
        latitude: 31.55,
        longitude: 74.34,
        countryCode: 'IR',
        fromDevice: false,
      ),
      'karachi',
    )[Prayer.asr]!;
    expect(asLahore.difference(asOther).inMinutes, greaterThan(30));
  });

  test('upcoming prayers skip sunrise and passed times', () {
    final now = DateTime(2026, 12, 8, 10); // noon in Cairo
    final next = upcomingPrayers(now, cairo, 'egyptian');
    expect(next.first.$1, Prayer.asr);
    expect(next.map((e) => e.$1), isNot(contains(Prayer.sunrise)));
    expect(next.every((e) => e.$2.isAfter(now)), isTrue);
    expect(next, hasLength(3 + 5));
  });

  group('alert scheduler', () {
    late AppSettings settings;
    late FakePrayerAlerts alerts;
    late PrayerAlertScheduler scheduler;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = await AppSettings.load();
      alerts = FakePrayerAlerts();
      scheduler = PrayerAlertScheduler(
        settings,
        alerts,
        now: () => DateTime(2026, 12, 8, 10),
      )..start();
      await pumpEventQueue();
    });

    tearDown(() => scheduler.stop());

    test('sets ten days of prayers, and follows the settings', () async {
      expect(alerts.scheduled, isNull);
      settings.prayerAlerts = true;
      await pumpEventQueue();
      expect(alerts.scheduled, isNull, reason: 'no place yet');

      settings.place = cairo;
      await pumpEventQueue();
      expect(alerts.scheduled, hasLength(3 + 9 * 5));
      expect(alerts.sound, '');

      settings.prayerSound = 'makkah';
      await pumpEventQueue();
      expect(alerts.sound, 'makkah');

      final before = alerts.scheduled!.last.$2; // Isha differs
      settings.prayerMethod = 'ummAlQura';
      await pumpEventQueue();
      expect(alerts.scheduled!.last.$2, isNot(before));

      final cancels = alerts.cancels;
      settings.nightMode = true;
      await pumpEventQueue();
      expect(alerts.cancels, cancels, reason: 'unrelated change');

      settings.prayerAlerts = false;
      await pumpEventQueue();
      expect(alerts.scheduled, isNull);
    });

    test('the reminder before prayer works on its own', () async {
      settings.place = cairo;
      settings.prayerBeforeMinutes = 10;
      await pumpEventQueue();
      expect(alerts.scheduled, hasLength(3 + 9 * 5));
      expect(alerts.beforeMinutes, 10);
      expect(alerts.atTime, isFalse, reason: 'prayer alert is still off');

      settings.prayerAlerts = true;
      await pumpEventQueue();
      expect(alerts.atTime, isTrue);
      expect(alerts.beforeMinutes, 10);

      settings.prayerBeforeMinutes = 0;
      await pumpEventQueue();
      expect(alerts.beforeMinutes, 0);
      expect(alerts.scheduled, isNotNull);

      settings.prayerAlerts = false;
      await pumpEventQueue();
      expect(alerts.scheduled, isNull);
    });
  });

  group('Prayer screen', () {
    late AppSettings settings;
    late FakePrayerAlerts alerts;
    late FakeLocation location;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = await AppSettings.load();
      alerts = FakePrayerAlerts();
      location = FakeLocation((30.0444, 31.2357));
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
          home: PrayerScreen(
            clock: () => DateTime(2026, 12, 8, 10),
            services: AppServices(
              settings: settings,
              auth: FakeAuthService(signedInAs: 'محمد'),
              khatmas: FakeKhatmaRepository(),
              location: location,
              prayerAlerts: alerts,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('finds the place and shows the next prayer', (tester) async {
      await pump(tester);
      expect(location.calls, 1);
      expect(settings.place?.countryCode, 'EG');
      expect(find.text('الصلاة الجاية: العصر'), findsOneWidget);
      expect(find.text('الفجر'), findsOneWidget);
      expect(find.text('الشروق'), findsOneWidget);
      expect(
        find.text('طريقة الحساب: الهيئة المصرية العامة للمساحة'),
        findsOneWidget,
      );
    });

    testWidgets('turning on the reminder asks for permission', (tester) async {
      settings.place = cairo;
      await pump(tester);
      expect(location.calls, 0, reason: 'saved place is used');
      final toggle = find.text('تنبيه عند كل صلاة');
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(alerts.permissionAsks, 1);
      expect(settings.prayerAlerts, isTrue);

      // The sound can be one of the adhans; the usual sound is the default.
      expect(settings.prayerSound, '');
      final egypt = find.text('أذان مصر');
      await tester.ensureVisible(egypt);
      await tester.pumpAndSettle();
      await tester.tap(egypt);
      await tester.pumpAndSettle();
      expect(settings.prayerSound, 'egypt');
      await tester.tap(find.byTooltip('اسمع الصوت').at(1));
      expect(alerts.previews, ['egypt']);

      alerts.allow = false;
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(settings.prayerAlerts, isFalse, reason: 'off needs no permission');
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(settings.prayerAlerts, isFalse);
      expect(find.textContaining('الإشعارات مقفولة'), findsOneWidget);
    });

    testWidgets('the reminder before prayer is picked in minutes', (
      tester,
    ) async {
      settings.place = cairo;
      await pump(tester);
      final tile = find.text('تذكير قبل الصلاة');
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      expect(find.text('مقفول'), findsOneWidget);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('قبل الأذان بـ 15 دقيقة'));
      await tester.pumpAndSettle();
      expect(alerts.permissionAsks, 1);
      expect(settings.prayerBeforeMinutes, 15);
      expect(find.text('قبل الأذان بـ 15 دقيقة'), findsOneWidget);

      await tester.tap(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('مقفول').last);
      await tester.pumpAndSettle();
      expect(settings.prayerBeforeMinutes, 0);
      expect(alerts.permissionAsks, 1, reason: 'off needs no permission');
    });

    testWidgets('the calculation method can be changed', (tester) async {
      settings.place = cairo;
      await pump(tester);
      final tile = find.text('طريقة حساب المواعيد');
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('أم القرى (مكة المكرمة)'));
      await tester.pumpAndSettle();
      expect(settings.prayerMethod, 'ummAlQura');
      final line = find.text('طريقة الحساب: أم القرى (مكة المكرمة)');
      await tester.scrollUntilVisible(
        line,
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(line, findsOneWidget);
    });
  });
}
