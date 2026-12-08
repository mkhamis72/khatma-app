import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../l10n/app_localizations.dart';
import '../settings/app_settings.dart';
import 'dhikr.dart';

/// A notification every day at the same time.
class DailyAlert {
  const DailyAlert(this.minutes, this.title, this.body);

  /// Minutes after midnight.
  final int minutes;
  final String title;
  final String body;

  @override
  bool operator ==(Object other) =>
      other is DailyAlert &&
      other.minutes == minutes &&
      other.title == title &&
      other.body == body;

  @override
  int get hashCode => Object.hash(minutes, title, body);
}

/// Daily adhkar reminders, set by the phone itself.
abstract class AdhkarAlerts {
  bool get supported;

  /// Asks to allow notifications. True when allowed.
  Future<bool> requestPermission();

  /// Replaces all earlier adhkar reminders with these.
  Future<void> replaceAll(List<DailyAlert> alerts);
}

/// Used on the web and in tests.
class NoAdhkarAlerts implements AdhkarAlerts {
  const NoAdhkarAlerts();

  @override
  bool get supported => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> replaceAll(List<DailyAlert> alerts) async {}
}

/// Needs the notifications plugin and time zones set up first, which
/// LocalReminderService.create does.
class LocalAdhkarAlerts implements AdhkarAlerts {
  /// Adhkar reminders use ids from here up.
  static const _firstId = 200;
  static const _maxCount = 100;

  final _plugin = FlutterLocalNotificationsPlugin();

  @override
  bool get supported => true;

  @override
  Future<bool> requestPermission() async =>
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission() ??
      true;

  @override
  Future<void> replaceAll(List<DailyAlert> alerts) async {
    for (var id = _firstId; id < _firstId + _maxCount; id++) {
      await _plugin.cancel(id: id);
    }
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final now = tz.TZDateTime.now(tz.local);
    var id = _firstId;
    for (final a in alerts.take(_maxCount)) {
      var at = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        a.minutes ~/ 60,
        a.minutes % 60,
      );
      if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
      await _plugin.zonedSchedule(
        id: id++,
        title: a.title,
        body: a.body,
        scheduledDate: at,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'adhkar',
            l10n.adhkarChannel,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }
}

/// The reminders the settings ask for.
List<DailyAlert> adhkarAlertsFor(AppSettings settings, AppLocalizations l10n) {
  String short(String text) =>
      text.length <= 80 ? text : '${text.substring(0, 80)}…';
  return [
    if (settings.morningAdhkarAt case final m?)
      DailyAlert(m, l10n.adhkarMorning, l10n.adhkarMorningAlert),
    if (settings.eveningAdhkarAt case final m?)
      DailyAlert(m, l10n.adhkarEvening, l10n.adhkarEveningAlert),
    for (final d in settings.customAdhkar)
      if (d.slot == DhikrSlot.custom && d.remind && d.minutes != null)
        DailyAlert(d.minutes!, l10n.adhkarMine, short(d.text)),
  ];
}

/// Keeps the adhkar reminders in step with the settings.
class AdhkarAlertScheduler {
  AdhkarAlertScheduler(this.settings, this.alerts);

  final AppSettings settings;
  final AdhkarAlerts alerts;
  List<DailyAlert>? _last;

  void start() {
    settings.addListener(_refresh);
    _refresh();
  }

  void stop() => settings.removeListener(_refresh);

  Future<void> _refresh() async {
    if (!alerts.supported) return;
    final next = adhkarAlertsFor(
      settings,
      lookupAppLocalizations(const Locale('ar')),
    );
    if (_last != null && _listEquals(_last!, next)) return;
    _last = next;
    await alerts.replaceAll(next);
  }

  static bool _listEquals(List<DailyAlert> a, List<DailyAlert> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
