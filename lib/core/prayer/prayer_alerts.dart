import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../l10n/app_localizations.dart';
import '../settings/app_settings.dart';
import 'prayer_times.dart';

/// The adhan sound is in `android/app/src/main/res/raw/adhan.mp3`
/// (Abdul-Basit recording, via PrayTimes.org).
const adhanSoundReady = true;

/// Notifications at prayer times, set by the phone itself so they work
/// without a connection.
abstract class PrayerAlerts {
  /// False where the platform can't schedule them (the web).
  bool get supported;

  /// Asks to allow notifications (and on time alarms). True when allowed.
  Future<bool> requestPermission();

  /// Replaces all earlier prayer notifications with these.
  Future<void> schedule(List<(Prayer, DateTime)> times, {required bool adhan});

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
    required bool adhan,
  }) async {}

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

  @override
  Future<void> schedule(
    List<(Prayer, DateTime)> times, {
    required bool adhan,
  }) async {
    await cancel();
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    final withAdhan = adhan && adhanSoundReady;
    // A channel's sound can't change once made, so each sound has its own.
    final details = NotificationDetails(
      android: withAdhan
          ? AndroidNotificationDetails(
              'prayer_adhan',
              l10n.prayerChannelAdhan,
              importance: Importance.max,
              priority: Priority.max,
              sound: const RawResourceAndroidNotificationSound('adhan'),
              category: AndroidNotificationCategory.alarm,
            )
          : AndroidNotificationDetails(
              'prayer',
              l10n.prayerChannel,
              importance: Importance.max,
              priority: Priority.max,
            ),
    );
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
      settings.prayerAdhan,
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
      adhan: settings.prayerAdhan,
    );
  }
}
