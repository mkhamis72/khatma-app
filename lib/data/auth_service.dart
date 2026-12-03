import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/web/web_links.dart';

enum GoogleResult {
  /// Signed in, or the guest account is now linked to Google.
  ok,

  /// The user closed the Google window.
  canceled,

  /// This Google account already has its own Khatma account, so it cannot
  /// be linked to the current guest account.
  alreadyUsed,
}

/// Who is using the app. Screens depend on this interface so tests can use
/// a fake instead of a live backend.
abstract class AuthService extends ChangeNotifier {
  bool get isSignedIn;

  /// Signed in with just a name (no Google or phone yet).
  bool get isGuest;

  /// Name shown to other members of a khatma.
  String? get displayName;

  /// Google email, when linked.
  String? get email;

  bool get googleAvailable;

  /// Sign-in with an email address and a 6-digit code sent to it.
  bool get emailAvailable;

  /// Emails a sign-in code to [email].
  Future<void> sendEmailCode(String email);

  /// Signs in with the code. False when the code is wrong or expired.
  Future<bool> verifyEmailCode(String email, String code);

  /// Signs in with just a name. The account can be linked to Google later,
  /// keeping its khatmas and shares.
  Future<void> signInAsGuest(String name);

  /// Signs in with Google, or links Google to the current guest account.
  Future<GoogleResult> continueWithGoogle();

  Future<void> updateDisplayName(String name);

  Future<void> signOut();

  /// Deletes the account for good (khatmas it owns pass to another member)
  /// and signs out.
  Future<void> deleteAccount();
}

class SupabaseAuthService extends AuthService {
  SupabaseAuthService(
    this._client, {
    required this.googleWebClientId,
    this.emailAvailable = false,
  }) {
    _sub = _client.auth.onAuthStateChange.listen((_) => _refresh());
    _refresh();
  }

  final SupabaseClient _client;

  /// OAuth Web client id; Google sign-in is hidden while it is empty.
  final String googleWebClientId;
  late final StreamSubscription<AuthState> _sub;
  String? _displayName;
  Future<void>? _googleInit;

  User? get _user => _client.auth.currentUser;

  @override
  bool get isSignedIn => _user != null;

  @override
  bool get isGuest => _user?.isAnonymous ?? false;

  @override
  String? get email => (_user?.email?.isEmpty ?? true) ? null : _user!.email;

  @override
  bool get googleAvailable => googleWebClientId.isNotEmpty;

  @override
  final bool emailAvailable;

  @override
  Future<void> sendEmailCode(String email) =>
      _client.auth.signInWithOtp(email: email.trim());

  @override
  Future<bool> verifyEmailCode(String email, String code) async {
    try {
      await _client.auth.verifyOTP(
        email: email.trim(),
        token: code.trim(),
        type: OtpType.email,
      );
      return true;
    } on AuthException {
      return false;
    }
  }

  @override
  String? get displayName =>
      _displayName ??
      _user?.userMetadata?['display_name'] as String? ??
      _user?.userMetadata?['full_name'] as String?;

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
  Future<GoogleResult> continueWithGoogle() async {
    if (kIsWeb) return _continueWithGoogleOnWeb();
    final google = GoogleSignIn.instance;
    _googleInit ??= google.initialize(serverClientId: googleWebClientId);
    await _googleInit;

    final String idToken;
    try {
      final account = await google.authenticate();
      idToken = account.authentication.idToken!;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return GoogleResult.canceled;
      }
      rethrow;
    }

    if (isGuest) {
      try {
        await _client.auth.linkIdentityWithIdToken(
          provider: OAuthProvider.google,
          idToken: idToken,
        );
      } on AuthException catch (e) {
        if (e.code == 'identity_already_exists') {
          return GoogleResult.alreadyUsed;
        }
        rethrow;
      }
    } else {
      await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
      );
    }
    await _client.auth.refreshSession();
    await _refresh();
    return GoogleResult.ok;
  }

  /// On the web, Google sign-in leaves the page and comes back to it; the
  /// session is picked up from the URL when the app starts again.
  Future<GoogleResult> _continueWithGoogleOnWeb() async {
    final back = signInReturnUrl(Uri.base).toString();
    if (isGuest) {
      await _client.auth.linkIdentity(OAuthProvider.google, redirectTo: back);
    } else {
      await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: back,
      );
    }
    // The page is navigating away; nothing to show here.
    return GoogleResult.canceled;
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
  Future<void> deleteAccount() async {
    await _client.rpc('delete_my_account');
    await signOut();
  }

  @override
  Future<void> signOut() async {
    if (_googleInit != null) await GoogleSignIn.instance.signOut();
    await _client.auth.signOut();
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
