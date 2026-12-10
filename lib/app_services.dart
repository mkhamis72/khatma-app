import 'package:flutter/foundation.dart';

import 'core/adhkar/adhkar_alerts.dart';
import 'core/location/compass.dart';
import 'core/location/location_service.dart';
import 'core/prayer/prayer_alerts.dart';
import 'core/push/push_service.dart';
import 'core/reminders/reminder_service.dart';
import 'core/settings/app_settings.dart';
import 'core/support/support_info.dart';
import 'core/update/app_update.dart';
import 'data/auth_service.dart';
import 'data/khatma_repository.dart';

/// The app's long-lived objects, handed to screens that need them.
class AppServices {
  AppServices({
    required this.settings,
    required this.auth,
    required this.khatmas,
    this.reminders = const NoReminders(),
    PushService? push,
    this.location = const NoLocation(),
    this.compass = const NoCompass(),
    this.prayerAlerts = const NoPrayerAlerts(),
    this.adhkarAlerts = const NoAdhkarAlerts(),
    this.support = const NoSupport(),
    this.updates = const NoUpdates(),
    String? inviteCode,
  }) : push = push ?? NoPush(),
       pendingInviteCode = ValueNotifier(inviteCode);

  final AppSettings settings;
  final AuthService auth;
  final KhatmaRepository khatmas;
  final ReminderService reminders;
  final PushService push;
  final LocationService location;
  final Compass compass;
  final PrayerAlerts prayerAlerts;
  final AdhkarAlerts adhkarAlerts;
  final SupportSource support;

  /// Tells the home screen when a newer APK is on the download link.
  final UpdateSource updates;

  /// An invite code from the link the app was opened with (web), waiting
  /// to be shown once the user is signed in.
  final ValueNotifier<String?> pendingInviteCode;
}
