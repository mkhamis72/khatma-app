import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'app_services.dart';
import 'core/backend/backend_config.dart';
import 'core/push/push_service.dart';
import 'core/reminders/reminder_service.dart';
import 'core/settings/app_settings.dart';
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
  await Supabase.initialize(
    url: BackendConfig.supabaseUrl,
    publishableKey: BackendConfig.supabaseAnonKey,
  );
  final client = Supabase.instance.client;
  final push = await FirebasePushService.create(client);
  runApp(
    KhatmaApp(
      services: AppServices(
        settings: settings,
        auth: SupabaseAuthService(
          client,
          // Google on the web needs its own setup; the name path works there.
          googleWebClientId: kIsWeb ? '' : BackendConfig.googleWebClientId,
          emailAvailable: BackendConfig.emailLogin,
        ),
        khatmas: SupabaseKhatmaRepository(client),
        reminders: reminders,
        push: push,
        // Web invite links look like https://…/khatma-app/?code=ABC234
        inviteCode: Uri.base.queryParameters['code'],
      ),
    ),
  );
}
