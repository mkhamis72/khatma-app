"""Temporary: strips plugins from the app to find which one stops the APK
installing on a Samsung S24 Ultra. Run from the repo root; edits in place.

  nopush   - no Firebase (push notifications)
  nonotif  - no Firebase and no local notifications (daily reminder)
"""
import re
import sys
from pathlib import Path

variant = sys.argv[1]


def edit(path, fn):
    p = Path(path)
    p.write_text(fn(p.read_text()))


def drop_lines(text, *needles):
    return '\n'.join(l for l in text.split('\n') if not any(n in l for n in needles))


# Push: keep the interface and NoPush; create() always returns NoPush.
def stub_push(t):
    t = t[: t.index('class FirebasePushService')]
    t = drop_lines(t, 'firebase_core', 'firebase_messaging', 'flutter_local_notifications',
                   'firebase_config', 'app_localizations', "show Locale")
    return t + '''class FirebasePushService {
  static Future<PushService> create(SupabaseClient client) async => NoPush();
}
'''


edit('lib/core/push/push_service.dart', stub_push)
edit('pubspec.yaml', lambda t: drop_lines(t, 'firebase_core:', 'firebase_messaging:'))
edit('android/app/src/main/AndroidManifest.xml', lambda t: re.sub(
    r'<meta-data\s+android:name="com.google.firebase[^>]*/>', '', t))

if variant == 'nonotif':
    def stub_reminders(t):
        t = t[: t.index('class LocalReminderService')]
        t = drop_lines(t, 'flutter_local_notifications', 'flutter_timezone', 'package:timezone',
                       'app_localizations', 'show Locale')
        return t + '''class LocalReminderService {
  static Future<ReminderService> create() async => const NoReminders();
}
'''
    edit('lib/core/reminders/reminder_service.dart', stub_reminders)
    edit('pubspec.yaml', lambda t: drop_lines(t, 'flutter_local_notifications:', 'timezone:'))
    edit('android/app/src/main/AndroidManifest.xml', lambda t: re.sub(
        r'<receiver[^>]*flutterlocalnotifications.ScheduledNotificationReceiver" />', '',
        re.sub(r'<receiver[^>]*ScheduledNotificationBootReceiver">.*?</receiver>', '',
               drop_lines(t, 'POST_NOTIFICATIONS', 'RECEIVE_BOOT_COMPLETED'), flags=re.S)))
    edit('android/app/build.gradle.kts', lambda t: drop_lines(
        t, 'isCoreLibraryDesugaringEnabled', 'desugar_jdk_libs', 'androidx.window'))
