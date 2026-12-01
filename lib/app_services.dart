import 'package:flutter/foundation.dart';

import 'core/reminders/reminder_service.dart';
import 'core/settings/app_settings.dart';
import 'data/auth_service.dart';
import 'data/khatma_repository.dart';

/// The app's long-lived objects, handed to screens that need them.
class AppServices {
  AppServices({
    required this.settings,
    required this.auth,
    required this.khatmas,
    this.reminders = const NoReminders(),
    String? inviteCode,
  }) : pendingInviteCode = ValueNotifier(inviteCode);

  final AppSettings settings;
  final AuthService auth;
  final KhatmaRepository khatmas;
  final ReminderService reminders;

  /// An invite code from the link the app was opened with (web), waiting
  /// to be shown once the user is signed in.
  final ValueNotifier<String?> pendingInviteCode;
}
