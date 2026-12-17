import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../adhkar/dhikr.dart';
import '../duas/dua.dart';
import '../location/place.dart';

/// Text sizes offered to the user. Starts larger than the system default
/// because most users are older.
enum FontSize {
  normal(1.0),
  large(1.2),
  larger(1.4),
  largest(1.65);

  const FontSize(this.scale);
  final double scale;
}

/// Device-local display preferences, saved between launches.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs)
    : _nightMode = _prefs.getBool(_nightKey) ?? false,
      _fontSize =
          FontSize.values.asNameMap()[_prefs.getString(_fontKey)] ??
          FontSize.large,
      _reminderMinutes = _prefs.getInt(_reminderKey);

  static const _nightKey = 'nightMode';
  static const _fontKey = 'fontSize';
  static const _reminderKey = 'reminderMinutes';

  /// Suggested reminder time when it is first turned on: 8 PM.
  static const defaultReminderMinutes = 20 * 60;

  static Future<AppSettings> load() async =>
      AppSettings._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;
  bool _nightMode;
  FontSize _fontSize;
  int? _reminderMinutes;

  bool get nightMode => _nightMode;
  FontSize get fontSize => _fontSize;

  /// Daily reading reminder, as minutes after midnight; null when off.
  int? get reminderMinutes => _reminderMinutes;

  set reminderMinutes(int? value) {
    if (value == _reminderMinutes) return;
    _reminderMinutes = value;
    if (value == null) {
      _prefs.remove(_reminderKey);
    } else {
      _prefs.setInt(_reminderKey, value);
    }
    notifyListeners();
  }

  set nightMode(bool value) {
    if (value == _nightMode) return;
    _nightMode = value;
    _prefs.setBool(_nightKey, value);
    notifyListeners();
  }

  set fontSize(FontSize value) {
    if (value == _fontSize) return;
    _fontSize = value;
    _prefs.setString(_fontKey, value.name);
    notifyListeners();
  }

  /// Mushaf page the reader last had open (1..604).
  int get lastMushafPage => _prefs.getInt('lastMushafPage') ?? 1;
  set lastMushafPage(int page) => _prefs.setInt('lastMushafPage', page);

  /// Pages of a share (by claim id) read in the Mushaf so far, kept so a
  /// half-read quarter isn't lost when the Mushaf is closed.
  Set<int> sharePages(String claimId) => {
    for (final p in _prefs.getStringList('sharePages:$claimId') ?? const [])
      ?int.tryParse(p),
  };
  void setSharePages(String claimId, Iterable<int> pages) => _prefs
      .setStringList('sharePages:$claimId', [for (final p in pages) '$p']);

  /// Last Mushaf page seen while reading a share (by claim id).
  int? shareLastPage(String claimId) => _prefs.getInt('shareLastPage:$claimId');
  void setShareLastPage(String claimId, int page) =>
      _prefs.setInt('shareLastPage:$claimId', page);

  /// Mushaf shown as large flowing text instead of the printed lines.
  bool get mushafLargeText => _prefs.getBool('mushafLargeText') ?? false;
  set mushafLargeText(bool value) {
    if (value == mushafLargeText) return;
    _prefs.setBool('mushafLargeText', value);
    notifyListeners();
  }

  /// Where the user is, for the Qibla and prayer times; null until known.
  Place? get place {
    final raw = _prefs.getString('place');
    if (raw == null) return null;
    try {
      return Place.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } catch (_) {
      return null;
    }
  }

  set place(Place? value) {
    if (value == null) {
      _prefs.remove('place');
    } else {
      _prefs.setString('place', jsonEncode(value.toJson()));
    }
    notifyListeners();
  }

  /// Prayer calculation method chosen by the user (an adhan_dart method
  /// name); null follows the country.
  String? get prayerMethod => _prefs.getString('prayerMethod');
  set prayerMethod(String? value) {
    if (value == prayerMethod) return;
    if (value == null) {
      _prefs.remove('prayerMethod');
    } else {
      _prefs.setString('prayerMethod', value);
    }
    notifyListeners();
  }

  /// A notification at each of the five prayers.
  bool get prayerAlerts => _prefs.getBool('prayerAlerts') ?? false;
  set prayerAlerts(bool value) {
    if (value == prayerAlerts) return;
    _prefs.setBool('prayerAlerts', value);
    notifyListeners();
  }

  /// Sound of the prayer notification: '' for the phone's usual sound, or
  /// one of the adhans (see `adhanSounds`).
  String get prayerSound => _prefs.getString('prayerSound') ?? '';
  set prayerSound(String value) {
    if (value == prayerSound) return;
    _prefs.setString('prayerSound', value);
    notifyListeners();
  }

  /// A reminder this many minutes before each of the five prayers; 0 when
  /// off. Works with or without the notification at the prayer itself.
  int get prayerBeforeMinutes => _prefs.getInt('prayerBeforeMinutes') ?? 0;
  set prayerBeforeMinutes(int value) {
    if (value == prayerBeforeMinutes) return;
    _prefs.setInt('prayerBeforeMinutes', value);
    notifyListeners();
  }

  /// Morning and evening adhkar reminders, as minutes after midnight;
  /// null when off.
  int? get morningAdhkarAt => _prefs.getInt('morningAdhkarAt');
  set morningAdhkarAt(int? value) => _setInt('morningAdhkarAt', value);
  int? get eveningAdhkarAt => _prefs.getInt('eveningAdhkarAt');
  set eveningAdhkarAt(int? value) => _setInt('eveningAdhkarAt', value);

  /// Suggested times when the reminders are first turned on.
  static const defaultMorningAdhkar = 7 * 60;
  static const defaultEveningAdhkar = 17 * 60;

  void _setInt(String key, int? value) {
    if (value == null) {
      _prefs.remove(key);
    } else {
      _prefs.setInt(key, value);
    }
    notifyListeners();
  }

  /// Adhkar the user added, in the order added.
  List<CustomDhikr> get customAdhkar {
    final raw = _prefs.getString('customAdhkar');
    if (raw == null) return const [];
    try {
      return [
        for (final j in jsonDecode(raw) as List)
          CustomDhikr.fromJson(j as Map<String, Object?>),
      ];
    } catch (_) {
      return const [];
    }
  }

  set customAdhkar(List<CustomDhikr> value) {
    _prefs.setString(
      'customAdhkar',
      jsonEncode([for (final d in value) d.toJson()]),
    );
    notifyListeners();
  }

  /// Duas the user added, in the order added.
  List<CustomDua> get customDuas {
    final raw = _prefs.getString('customDuas');
    if (raw == null) return const [];
    try {
      return [
        for (final j in jsonDecode(raw) as List)
          CustomDua.fromJson(j as Map<String, Object?>),
      ];
    } catch (_) {
      return const [];
    }
  }

  set customDuas(List<CustomDua> value) {
    _prefs.setString(
      'customDuas',
      jsonEncode([for (final d in value) d.toJson()]),
    );
    notifyListeners();
  }

  /// Last completed round of a khatma whose celebration this device showed.
  int seenRound(String khatmaId) => _prefs.getInt('seenRound:$khatmaId') ?? 0;

  Future<void> markRoundSeen(String khatmaId, int round) =>
      _prefs.setInt('seenRound:$khatmaId', round);
}
