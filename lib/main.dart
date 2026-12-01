import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/backend/backend_config.dart';
import 'core/settings/app_settings.dart';
import 'data/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await AppSettings.load();
  await Supabase.initialize(
    url: BackendConfig.supabaseUrl,
    publishableKey: BackendConfig.supabaseAnonKey,
  );
  final auth = SupabaseAuthService(Supabase.instance.client);
  runApp(KhatmaApp(settings: settings, auth: auth));
}
