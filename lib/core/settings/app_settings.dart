import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
          FontSize.large;

  static const _nightKey = 'nightMode';
  static const _fontKey = 'fontSize';

  static Future<AppSettings> load() async =>
      AppSettings._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;
  bool _nightMode;
  FontSize _fontSize;

  bool get nightMode => _nightMode;
  FontSize get fontSize => _fontSize;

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

  /// Last completed round of a khatma whose celebration this device showed.
  int seenRound(String khatmaId) => _prefs.getInt('seenRound:$khatmaId') ?? 0;

  Future<void> markRoundSeen(String khatmaId, int round) =>
      _prefs.setInt('seenRound:$khatmaId', round);
}
