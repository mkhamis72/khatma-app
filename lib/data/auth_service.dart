import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Who is using the app. Screens depend on this interface so tests can use
/// a fake instead of a live backend.
abstract class AuthService extends ChangeNotifier {
  bool get isSignedIn;

  /// Name shown to other members of a khatma.
  String? get displayName;

  /// Signs in with just a name. The account can be linked to Google later,
  /// keeping its khatmas and shares.
  Future<void> signInAsGuest(String name);

  Future<void> updateDisplayName(String name);
}

class SupabaseAuthService extends AuthService {
  SupabaseAuthService(this._client) {
    _sub = _client.auth.onAuthStateChange.listen((_) => _refresh());
    _refresh();
  }

  final SupabaseClient _client;
  late final StreamSubscription<AuthState> _sub;
  String? _displayName;

  User? get _user => _client.auth.currentUser;

  @override
  bool get isSignedIn => _user != null;

  @override
  String? get displayName =>
      _displayName ?? _user?.userMetadata?['display_name'] as String?;

  Future<void> _refresh() async {
    final user = _user;
    if (user == null) {
      _displayName = null;
      notifyListeners();
      return;
    }
    notifyListeners();
    try {
      final row = await _client
          .from('profiles')
          .select('display_name')
          .eq('id', user.id)
          .maybeSingle();
      _displayName = row?['display_name'] as String?;
      notifyListeners();
    } catch (_) {
      // Offline or not set up yet: keep the name from sign-up metadata.
    }
  }

  @override
  Future<void> signInAsGuest(String name) async {
    await _client.auth.signInAnonymously(data: {'display_name': name.trim()});
  }

  @override
  Future<void> updateDisplayName(String name) async {
    final user = _user;
    if (user == null) return;
    final trimmed = name.trim();
    await _client
        .from('profiles')
        .update({'display_name': trimmed})
        .eq('id', user.id);
    await _client.auth.updateUser(
      UserAttributes(data: {'display_name': trimmed}),
    );
    _displayName = trimmed;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
