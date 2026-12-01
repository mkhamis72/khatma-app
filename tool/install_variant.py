"""Temporary: strips plugins from the app to find which one stops the APK
installing on a Samsung S24 Ultra. Run from the repo root; edits in place.

  nopush   - no Firebase (push notifications)
  nonotif  - no Firebase and no local notifications (daily reminder)
"""
import re
import sys
from pathlib import Path

variant = sys.argv[1]
MANIFEST = 'android/app/src/main/AndroidManifest.xml'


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


if variant == 'releasekey':
    sys.exit(0)  # full app; CI signs it with a new non-debug key

OLD = {'fcm16': ('^4.0.0', '^16.0.0'), 'fcm15': ('^3.6.0', '^15.1.0')}
if variant in OLD:
    core, msg = OLD[variant]
    edit('pubspec.yaml', lambda t: t.replace('firebase_core: ^5.2.0', 'firebase_core: ' + core)
         .replace('firebase_messaging: ^17.1.0', 'firebase_messaging: ' + msg))
    sys.exit(0)

if variant == 'nomsgmanifest':
    # Full app code, but none of firebase_messaging's manifest entries.
    def remove(t):
        t = t.replace('<manifest xmlns:android="http://schemas.android.com/apk/res/android">',
                      '<manifest xmlns:android="http://schemas.android.com/apk/res/android"\n'
                      '    xmlns:tools="http://schemas.android.com/tools">')
        perms = ''.join(f'<uses-permission android:name="{n}" tools:node="remove" />\n' for n in (
            'com.google.android.c2dm.permission.RECEIVE', 'android.permission.WAKE_LOCK',
            'android.permission.ACCESS_NETWORK_STATE'))
        t = t.replace('<application', perms + '    <application', 1)
        rm = ''.join(f'<{k} android:name="{n}" tools:node="remove" />\n' for k, n in (
            ('receiver', 'io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingReceiver'),
            ('receiver', 'com.google.firebase.iid.FirebaseInstanceIdReceiver'),
            ('service', 'io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingBackgroundService'),
            ('service', 'io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService'),
            ('service', 'com.google.firebase.messaging.FirebaseMessagingService'),
            ('provider', 'io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingInitProvider'),
            ('service', 'com.google.android.datatransport.runtime.backends.TransportBackendDiscovery'),
            ('service', 'com.google.android.datatransport.runtime.scheduling.jobscheduling.JobInfoSchedulerService'),
            ('receiver', 'com.google.android.datatransport.runtime.scheduling.jobscheduling.AlarmManagerSchedulerBroadcastReceiver'),
        ))
        return t.replace('</application>', rm + '</application>')
    edit(MANIFEST, remove)
    sys.exit(0)

if variant == 'noc2dm':
    # Full app, minus the exported FCM receivers and the c2dm permission.
    def remove(t):
        t = t.replace('<manifest xmlns:android="http://schemas.android.com/apk/res/android">',
                      '<manifest xmlns:android="http://schemas.android.com/apk/res/android"\n'
                      '    xmlns:tools="http://schemas.android.com/tools">')
        t = t.replace('<application', '<uses-permission android:name="com.google.android.c2dm.permission.RECEIVE" tools:node="remove" />\n    <application', 1)
        rm = ''.join(f'<receiver android:name="{n}" tools:node="remove" />\n' for n in (
            'io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingReceiver',
            'com.google.firebase.iid.FirebaseInstanceIdReceiver'))
        return t.replace('</application>', rm + '</application>')
    edit(MANIFEST, remove)
    sys.exit(0)

if variant == 'coreonly':
    edit('pubspec.yaml', lambda t: drop_lines(t, 'firebase_messaging:'))

edit('lib/core/push/push_service.dart', stub_push)
if variant != 'coreonly':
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
