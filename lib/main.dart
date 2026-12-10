import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'app_services.dart';
import 'core/adhkar/adhkar_alerts.dart';
import 'core/backend/backend_config.dart';
import 'core/location/compass.dart';
import 'core/location/location_service.dart';
import 'core/prayer/prayer_alerts.dart';
import 'core/push/push_service.dart';
import 'core/reminders/reminder_service.dart';
import 'core/settings/app_settings.dart';
import 'core/support/support_info.dart';
import 'core/update/app_update.dart';
import 'core/web/web_links.dart';
import 'data/auth_service.dart';
import 'data/supabase_khatma_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await AppSettings.load();
  final reminders = await LocalReminderService.create();
  // Schedule again on every start so a changed time zone is picked up.
  if (settings.reminderMinutes case final m?) {
    reminders.scheduleDaily(m ~/ 60, m % 60).ignore();
  }
  final PrayerAlerts prayerAlerts = reminders.supported
      ? LocalPrayerAlerts()
      : const NoPrayerAlerts();
  // Sets the coming days' prayer alerts now and whenever settings change.
  PrayerAlertScheduler(settings, prayerAlerts).start();
  final AdhkarAlerts adhkarAlerts = reminders.supported
      ? LocalAdhkarAlerts()
      : const NoAdhkarAlerts();
  AdhkarAlertScheduler(settings, adhkarAlerts).start();
  await Supabase.initialize(
    url: BackendConfig.supabaseUrl,
    publishableKey: BackendConfig.supabaseAnonKey,
    // Invite links carry a short ?code= that is not a sign-in result.
    authOptions: const FlutterAuthClientOptions(
      detectSessionInUriPredicate: isAuthReturn,
    ),
  );
  final client = Supabase.instance.client;
  final push = await FirebasePushService.create(client);
  runApp(
    KhatmaApp(
      services: AppServices(
        settings: settings,
        auth: SupabaseAuthService(
          client,
          googleWebClientId: BackendConfig.googleWebClientId,
          emailAvailable: BackendConfig.emailLogin,
        ),
        khatmas: SupabaseKhatmaRepository(client),
        reminders: reminders,
        push: push,
        location: DeviceLocationService(),
        compass: SensorCompass(),
        prayerAlerts: prayerAlerts,
        adhkarAlerts: adhkarAlerts,
        support: SupabaseSupportSource(client),
        // Sideloaded Android builds only: the Play Store updates its own.
        updates:
            !kIsWeb &&
                defaultTargetPlatform == TargetPlatform.android &&
                !BackendConfig.playStore
            ? GitHubReleaseUpdates()
            : const NoUpdates(),
        // Web invite links look like https://…/khatma-app/?invite=ABC234
        inviteCode: inviteCodeFrom(Uri.base),
      ),
    ),
  );
}
