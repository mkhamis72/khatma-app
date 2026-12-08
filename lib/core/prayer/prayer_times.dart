import 'package:adhan_dart/adhan_dart.dart' as adhan;

import '../location/countries.dart';
import '../location/place.dart';

/// The day's times, in order. Sunrise is shown but has no prayer.
enum Prayer {
  fajr,
  sunrise,
  dhuhr,
  asr,
  maghrib,
  isha;

  bool get isPrayer => this != sunrise;
}

/// Calculation methods offered in Settings, with their names.
const prayerMethodNames = <String, (String ar, String en)>{
  'egyptian': ('الهيئة المصرية العامة للمساحة', 'Egyptian General Authority'),
  'ummAlQura': ('أم القرى (مكة المكرمة)', 'Umm al-Qura, Makkah'),
  'muslimWorldLeague': ('رابطة العالم الإسلامي', 'Muslim World League'),
  'dubai': ('دبي', 'Dubai'),
  'kuwait': ('الكويت', 'Kuwait'),
  'qatar': ('قطر', 'Qatar'),
  'gulfRegion': ('منطقة الخليج', 'Gulf region'),
  'jordan': ('الأردن', 'Jordan'),
  'tunisia': ('تونس', 'Tunisia'),
  'algerian': ('الجزائر', 'Algeria'),
  'morocco': ('المغرب', 'Morocco'),
  'turkiye': ('تركيا (ديانت)', 'Turkiye (Diyanet)'),
  'tehran': ('طهران', 'Tehran'),
  'jafari': ('الجعفري', 'Jafari'),
  'karachi': ('جامعة العلوم الإسلامية بكراتشي', 'Karachi'),
  'indonesian': ('إندونيسيا', 'Indonesia'),
  'singapore': ('سنغافورة وماليزيا', 'Singapore and Malaysia'),
  'russia': ('روسيا', 'Russia'),
  'france': ('فرنسا', 'France (UOIF)'),
  'portugal': ('البرتغال', 'Portugal'),
  'northAmerica': ('أمريكا الشمالية (ISNA)', 'North America (ISNA)'),
  'moonsightingCommittee': ('لجنة رؤية الهلال', 'Moonsighting Committee'),
};

/// Countries where Asr is usually given by the Hanafi shadow rule.
const _hanafiCountries = {'PK', 'AF', 'IN', 'BD'};

Country countryOf(Place place) => countries.firstWhere(
  (c) => c.code == place.countryCode,
  orElse: () => countries.first,
);

/// The method in use: the user's choice, else the country's.
String prayerMethodFor(Place place, String? chosen) =>
    chosen != null && prayerMethodNames.containsKey(chosen)
    ? chosen
    : countryOf(place).method;

adhan.CalculationParameters _parameters(String method) => switch (method) {
  'algerian' => adhan.CalculationMethodParameters.algerian(),
  'dubai' => adhan.CalculationMethodParameters.dubai(),
  'egyptian' => adhan.CalculationMethodParameters.egyptian(),
  'france' => adhan.CalculationMethodParameters.france(),
  'gulfRegion' => adhan.CalculationMethodParameters.gulfRegion(),
  'indonesian' => adhan.CalculationMethodParameters.indonesian(),
  'jafari' => adhan.CalculationMethodParameters.jafari(),
  'jordan' => adhan.CalculationMethodParameters.jordan(),
  'karachi' => adhan.CalculationMethodParameters.karachi(),
  'kuwait' => adhan.CalculationMethodParameters.kuwait(),
  'moonsightingCommittee' =>
    adhan.CalculationMethodParameters.moonsightingCommittee(),
  'morocco' => adhan.CalculationMethodParameters.morocco(),
  'northAmerica' => adhan.CalculationMethodParameters.northAmerica(),
  'portugal' => adhan.CalculationMethodParameters.portugal(),
  'qatar' => adhan.CalculationMethodParameters.qatar(),
  'russia' => adhan.CalculationMethodParameters.russia(),
  'singapore' => adhan.CalculationMethodParameters.singapore(),
  'tehran' => adhan.CalculationMethodParameters.tehran(),
  'tunisia' => adhan.CalculationMethodParameters.tunisia(),
  'turkiye' => adhan.CalculationMethodParameters.turkiye(),
  'ummAlQura' => adhan.CalculationMethodParameters.ummAlQura(),
  _ => adhan.CalculationMethodParameters.muslimWorldLeague(),
};

/// The six times of the calendar day [day], in the phone's time zone.
Map<Prayer, DateTime> prayerTimesOn(DateTime day, Place place, String method) {
  final params = _parameters(method);
  if (_hanafiCountries.contains(place.countryCode)) {
    params.madhab = adhan.Madhab.hanafi;
  }
  final t = adhan.PrayerTimes(
    date: DateTime(day.year, day.month, day.day),
    coordinates: adhan.Coordinates(place.latitude, place.longitude),
    calculationParameters: params,
  );
  return {
    Prayer.fajr: t.fajr.toLocal(),
    Prayer.sunrise: t.sunrise.toLocal(),
    Prayer.dhuhr: t.dhuhr.toLocal(),
    Prayer.asr: t.asr.toLocal(),
    Prayer.maghrib: t.maghrib.toLocal(),
    Prayer.isha: t.isha.toLocal(),
  };
}

/// The five prayers after [now] for the next [days] days, in order.
List<(Prayer, DateTime)> upcomingPrayers(
  DateTime now,
  Place place,
  String method, {
  int days = 1,
}) {
  final out = <(Prayer, DateTime)>[];
  for (var d = 0; d <= days; d++) {
    final day = DateTime(now.year, now.month, now.day + d);
    for (final e in prayerTimesOn(day, place, method).entries) {
      if (e.key.isPrayer && e.value.isAfter(now)) out.add((e.key, e.value));
    }
  }
  return out;
}
