import 'core/settings/app_settings.dart';
import 'data/auth_service.dart';
import 'data/khatma_repository.dart';

/// The app's long-lived objects, handed to screens that need them.
class AppServices {
  const AppServices({
    required this.settings,
    required this.auth,
    required this.khatmas,
  });

  final AppSettings settings;
  final AuthService auth;
  final KhatmaRepository khatmas;
}
