import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../l10n/app_localizations.dart';

/// A reading reminder shown by the phone itself every day at the same time,
/// so it works without an account or a connection.
abstract class ReminderService {
  /// False where the platform can't schedule reminders (the web).
  bool get supported;

  /// Asks the user to allow notifications. True when they are allowed.
  Future<bool> requestPermission();

  /// Replaces any earlier reminder with one every day at [hour]:[minute].
  Future<void> scheduleDaily(int hour, int minute);

  Future<void> cancel();
}

/// Used on the web and in tests.
class NoReminders implements ReminderService {
  const NoReminders();

  @override
  bool get supported => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> scheduleDaily(int hour, int minute) async {}

  @override
  Future<void> cancel() async {}
}

class LocalReminderService implements ReminderService {
  LocalReminderService._(this._plugin);

  static const _id = 1;

  final FlutterLocalNotificationsPlugin _plugin;

  static Future<ReminderService> create() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const NoReminders();
    }
    tz_data.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // Unknown zone name: keep UTC rather than lose the reminder.
    }
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    return LocalReminderService._(plugin);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  bool get supported => true;

  @override
  Future<bool> requestPermission() async =>
      await _android?.requestNotificationsPermission() ?? true;

  @override
  Future<void> scheduleDaily(int hour, int minute) async {
    // The app is Arabic only for now; follow the app locale once it isn't.
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    await _plugin.cancel(id: _id);
    await _plugin.zonedSchedule(
      id: _id,
      title: l10n.reminderTitle,
      body: l10n.reminderBody,
      scheduledDate: at,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reading',
          l10n.reminderChannel,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      // Inexact is fine for a reading reminder and needs no extra permission.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  @override
  Future<void> cancel() => _plugin.cancel(id: _id);
}
