import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../l10n/app_localizations.dart';
import '../settings/app_settings.dart';
import 'prayer_times.dart';

/// The adhans the user can pick, by the name of their file in
/// `android/app/src/main/res/raw/adhan_<name>.mp3` (recordings via
/// PrayTimes.org).
const adhanSounds = ['egypt', 'makkah', 'madinah', 'abdulbasit', 'minshawi'];

String adhanName(AppLocalizations l10n, String sound) => switch (sound) {
  'egypt' => l10n.adhanEgypt,
  'makkah' => l10n.adhanMakkah,
  'madinah' => l10n.adhanMadinah,
  'abdulbasit' => l10n.adhanAbdulBasit,
  'minshawi' => l10n.adhanMinshawi,
  _ => l10n.prayerSoundNormal,
};

/// Notifications at prayer times, set by the phone itself so they work
/// without a connection.
abstract class PrayerAlerts {
  /// False where the platform can't schedule them (the web).
  bool get supported;

  /// Asks to allow notifications (and on time alarms). True when allowed.
  Future<bool> requestPermission();

  /// Replaces all earlier prayer notifications with these, played with
  /// [sound] (see `AppSettings.prayerSound`).
  Future<void> schedule(
    List<(Prayer, DateTime)> times, {
    required String sound,
  });

  /// Shows a notification now with [sound], so the user can hear it.
  Future<void> preview(String sound);

  Future<void> cancel();
}

/// Used on the web and in tests.
class NoPrayerAlerts implements PrayerAlerts {
  const NoPrayerAlerts();

  @override
  bool get supported => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> schedule(
    List<(Prayer, DateTime)> times, {
    required String sound,
  }) async {}

  @override
  Future<void> preview(String sound) async {}

  @override
  Future<void> cancel() async {}
}

/// Needs the notifications plugin and time zones set up first, which
/// LocalReminderService.create does.
class LocalPrayerAlerts implements PrayerAlerts {
  LocalPrayerAlerts();

  /// Prayer notifications use ids from here up; the reading reminder is 1.
  static const _firstId = 100;
  static const _maxCount = 60;

  final _plugin = FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  bool get supported => true;

  @override
  Future<bool> requestPermission() async {
    final allowed = await _android?.requestNotificationsPermission() ?? true;
    if (allowed && await _android?.canScheduleExactNotifications() == false) {
      // Without this Android may hold the alert back for several minutes.
      await _android?.requestExactAlarmsPermission();
    }
    return allowed;
  }

  static NotificationDetails _details(AppLocalizations l10n, String sound) {
    // A channel's sound can't change once made, so each sound has its own.
    return NotificationDetails(
      android: adhanSounds.contains(sound)
          ? AndroidNotificationDetails(
              'prayer_adhan_$sound',
              l10n.prayerChannelAdhan(adhanName(l10n, sound)),
              importance: Importance.max,
              priority: Priority.max,
              sound: RawResourceAndroidNotificationSound('adhan_$sound'),
              category: AndroidNotificationCategory.alarm,
            )
          : AndroidNotificationDetails(
              'prayer',
              l10n.prayerChannel,
              importance: Importance.max,
              priority: Priority.max,
            ),
    );
  }

  @override
  Future<void> preview(String sound) async {
    final l10n = lookupAppLocalizations(const Locale('ar'));
    await _plugin.show(
      id: _firstId - 1,
      title: l10n.prayerAlertTitle(l10n.prayerDhuhr),
      body: adhanName(l10n, sound),
      notificationDetails: _details(l10n, sound),
    );
  }

  @override
  Future<void> schedule(
    List<(Prayer, DateTime)> times, {
    required String sound,
  }) async {
    await cancel();
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    final details = _details(l10n, sound);
    var id = _firstId;
    for (final (prayer, at) in times.take(_maxCount)) {
      final name = prayerName(l10n, prayer);
      await _plugin.zonedSchedule(
        id: id++,
        title: l10n.prayerAlertTitle(name),
        body: l10n.prayerAlertBody(name),
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        notificationDetails: details,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  @override
  Future<void> cancel() async {
    for (var id = _firstId; id < _firstId + _maxCount; id++) {
      await _plugin.cancel(id: id);
    }
  }
}

String prayerName(AppLocalizations l10n, Prayer p) => switch (p) {
  Prayer.fajr => l10n.prayerFajr,
  Prayer.sunrise => l10n.prayerSunrise,
  Prayer.dhuhr => l10n.prayerDhuhr,
  Prayer.asr => l10n.prayerAsr,
  Prayer.maghrib => l10n.prayerMaghrib,
  Prayer.isha => l10n.prayerIsha,
};

/// Keeps the prayer notifications in step with the settings: sets them
/// again whenever the place, method, sound or switch changes, and on start
/// (so the coming days are always covered).
class PrayerAlertScheduler {
  PrayerAlertScheduler(this.settings, this.alerts, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AppSettings settings;
  final PrayerAlerts alerts;
  final DateTime Function() _now;
  String? _last;

  /// Days ahead to set; opening the app again extends them.
  static const days = 10;

  void start() {
    settings.addListener(_onChange);
    refresh();
  }

  void stop() => settings.removeListener(_onChange);

  void _onChange() {
    if (_signature() != _last) refresh();
  }

  String _signature() {
    final place = settings.place;
    return [
      settings.prayerAlerts,
      settings.prayerSound,
      settings.prayerMethod,
      place?.latitude,
      place?.longitude,
      place?.countryCode,
    ].join('|');
  }

  Future<void> refresh() async {
    if (!alerts.supported) return;
    _last = _signature();
    final place = settings.place;
    if (!settings.prayerAlerts || place == null) {
      await alerts.cancel();
      return;
    }
    final method = prayerMethodFor(place, settings.prayerMethod);
    await alerts.schedule(
      upcomingPrayers(_now(), place, method, days: days - 1),
      sound: settings.prayerSound,
    );
  }
}
