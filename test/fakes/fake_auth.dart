import 'package:khatma/data/auth_service.dart';

class FakeAuthService extends AuthService {
  FakeAuthService({
    String? signedInAs,
    this.googleAvailable = false,
    this.emailAvailable = false,
  }) : _name = signedInAs;

  String? _name;
  String? _email;
  bool failNext = false;
  GoogleResult googleResult = GoogleResult.ok;

  @override
  final bool googleAvailable;

  @override
  final bool emailAvailable;

  /// Addresses codes were sent to.
  final sentCodes = <String>[];
  String validCode = '123456';

  @override
  Future<void> sendEmailCode(String email) async {
    if (failNext) throw Exception('offline');
    sentCodes.add(email);
  }

  @override
  Future<bool> verifyEmailCode(String email, String code) async {
    if (code.trim() != validCode) return false;
    _email = email;
    _name ??= 'ضيف';
    notifyListeners();
    return true;
  }

  @override
  bool get isSignedIn => _name != null;

  @override
  bool get isGuest => isSignedIn && _email == null;

  @override
  String? get displayName => _name;

  @override
  String? get email => _email;

  @override
  Future<void> signInAsGuest(String name) async {
    if (failNext) throw Exception('offline');
    _name = name.trim();
    notifyListeners();
  }

  @override
  Future<GoogleResult> continueWithGoogle() async {
    if (googleResult == GoogleResult.ok) {
      _email = 'test@example.com';
      _name ??= 'Google User';
      notifyListeners();
    }
    return googleResult;
  }

  @override
  Future<void> updateDisplayName(String name) async {
    _name = name.trim();
    notifyListeners();
  }

  bool deleted = false;

  @override
  Future<void> deleteAccount() async {
    deleted = true;
    await signOut();
  }

  @override
  Future<void> signOut() async {
    _name = null;
    _email = null;
    notifyListeners();
  }
}
