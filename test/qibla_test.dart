import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/app_services.dart';
import 'package:khatma/core/location/compass.dart';
import 'package:khatma/core/location/countries.dart';
import 'package:khatma/core/location/location_service.dart';
import 'package:khatma/core/location/place.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:khatma/features/qibla/qibla_screen.dart';
import 'package:khatma/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_auth.dart';
import 'fakes/fake_khatma_repository.dart';

class FakeLocation implements LocationService {
  FakeLocation(this.result);
  (double, double)? result;
  int calls = 0;

  String? zone = 'Africa/Cairo';

  @override
  Future<(double, double)?> current() async {
    calls++;
    return result;
  }

  @override
  Future<String?> timeZone() async => zone;
}

class FakeCompass implements Compass {
  final controller = StreamController<double>.broadcast(sync: true);

  @override
  Stream<double> headings() => controller.stream;
}

void main() {
  group('Qibla maths', () {
    test('bearing from Cairo, London and Jakarta', () {
      Place at(double lat, double lng) => Place(
        latitude: lat,
        longitude: lng,
        countryCode: 'XX',
        fromDevice: true,
      );
      expect(at(30.0444, 31.2357).qibla, closeTo(136.1, 1));
      expect(at(51.5074, -0.1278).qibla, closeTo(118.99, 1));
      expect(at(-6.2088, 106.8456).qibla, closeTo(295.15, 1));
      expect(at(30.0444, 31.2357).kmToMakkah, closeTo(1280, 30));
    });

    test('country for a location', () {
      String at(double lat, double lng, String? zone) =>
          countryFor(countries, timeZoneCountries, lat, lng, zone).code;
      expect(at(21.5, 39.2, 'Asia/Riyadh'), 'SA'); // Jeddah
      expect(at(31.2, 29.9, 'Africa/Cairo'), 'EG'); // Alexandria
      expect(at(40.7, -74.0, 'America/New_York'), 'US');
      expect(at(34.05, -118.24, 'America/Los_Angeles'), 'US');
      // Unknown zone: the nearest capital.
      expect(at(53.48, -2.24, null), 'GB'); // Manchester
      // Phone still on home time while abroad: the zone is ignored.
      expect(at(51.5, -0.13, 'Africa/Cairo'), 'GB');
      for (final code in timeZoneCountries.values) {
        expect(countries.any((c) => c.code == code), isTrue, reason: code);
      }
    });

    test('every country has a known calculation method and unique code', () {
      const methods = {
        'egyptian',
        'ummAlQura',
        'dubai',
        'kuwait',
        'qatar',
        'gulfRegion',
        'jordan',
        'tunisia',
        'algerian',
        'morocco',
        'turkiye',
        'tehran',
        'karachi',
        'indonesian',
        'singapore',
        'russia',
        'france',
        'portugal',
        'northAmerica',
        'moonsightingCommittee',
        'muslimWorldLeague',
      };
      expect(countries.map((c) => c.code).toSet().length, countries.length);
      for (final c in countries) {
        expect(methods, contains(c.method), reason: c.code);
      }
    });

    test('compass heading from flat and tilted readings', () {
      // Phone flat, screen up, top pointing north: field points north and down.
      expect(headingFrom([0, 0, 9.8], [0, 20, -40]), closeTo(0, 0.5));
      // Top pointing east: north is to the phone's left (-x).
      expect(headingFrom([0, 0, 9.8], [-20, 0, -40]), closeTo(90, 0.5));
      // Top pointing west.
      expect(headingFrom([0, 0, 9.8], [20, 0, -40]), closeTo(270, 0.5));
      // Upright (gravity along y), facing north (back of phone toward north).
      expect(headingFrom([0, 9.8, 0], [0, -40, -20]), closeTo(0, 0.5));
    });
  });

  group('Qibla screen', () {
    late AppSettings settings;
    late FakeLocation location;
    late FakeCompass compass;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = await AppSettings.load();
      location = FakeLocation((30.0444, 31.2357));
      compass = FakeCompass();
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
          home: QiblaScreen(
            services: AppServices(
              settings: settings,
              auth: FakeAuthService(signedInAs: 'محمد'),
              khatmas: FakeKhatmaRepository(),
              location: location,
              compass: compass,
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('finds the location and guides the turn', (tester) async {
      await pump(tester);
      await tester.pump();
      expect(location.calls, 1);
      expect(settings.place?.countryCode, 'EG');
      expect(find.text('موقعك الحالي (مصر)'), findsOneWidget);
      expect(find.text('القبلة على ١٣٦ درجة من الشمال'), findsOneWidget);

      compass.controller.add(100);
      await tester.pump();
      expect(find.text('لِف يمين شوية'), findsOneWidget);
      compass.controller.add(170);
      await tester.pump();
      expect(find.text('لِف شمال شوية'), findsOneWidget);
      compass.controller.add(134);
      await tester.pump();
      expect(find.text('إنت متجه للقبلة ✓'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('no location: pick a country; no compass: fixed dial', (
      tester,
    ) async {
      location.result = null;
      await pump(tester);
      await tester.pump();
      expect(find.textContaining('مش قادرين نوصل لموقعك'), findsOneWidget);

      await tester.tap(find.text('اختار دولتك'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'السعو');
      await tester.pumpAndSettle();
      await tester.tap(find.text('السعودية'));
      await tester.pumpAndSettle();
      expect(settings.place?.countryCode, 'SA');
      expect(settings.place?.fromDevice, isFalse);
      expect(find.text('السعودية (على حسب العاصمة)'), findsOneWidget);

      // No compass readings arrive.
      await tester.pump(const Duration(seconds: 4));
      expect(find.textContaining('مفيهوش بوصلة'), findsOneWidget);
    });

    testWidgets('a saved place is used without asking for the location', (
      tester,
    ) async {
      settings.place = const Place(
        latitude: 51.5074,
        longitude: -0.1278,
        countryCode: 'GB',
        fromDevice: false,
      );
      await pump(tester);
      expect(location.calls, 0);
      expect(find.text('المملكة المتحدة (على حسب العاصمة)'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
    });
  });
}
