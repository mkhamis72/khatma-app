import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'app_services.dart';
import 'core/backend/backend_config.dart';
import 'core/settings/app_settings.dart';
import 'data/auth_service.dart';
import 'data/supabase_khatma_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await AppSettings.load();
  await Supabase.initialize(
    url: BackendConfig.supabaseUrl,
    publishableKey: BackendConfig.supabaseAnonKey,
  );
  final client = Supabase.instance.client;
  runApp(
    KhatmaApp(
      services: AppServices(
        settings: settings,
        auth: SupabaseAuthService(
          client,
          // Google on the web needs its own setup; the name path works there.
          googleWebClientId: kIsWeb ? '' : BackendConfig.googleWebClientId,
        ),
        khatmas: SupabaseKhatmaRepository(client),
        // Web invite links look like https://…/khatma-app/?code=ABC234
        inviteCode: Uri.base.queryParameters['code'],
      ),
    ),
  );
}
