import 'package:khatma/data/auth_service.dart';

class FakeAuthService extends AuthService {
  FakeAuthService({String? signedInAs, this.googleAvailable = false})
    : _name = signedInAs;

  String? _name;
  String? _email;
  bool failNext = false;
  GoogleResult googleResult = GoogleResult.ok;

  @override
  final bool googleAvailable;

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

  @override
  Future<void> signOut() async {
    _name = null;
    _email = null;
    notifyListeners();
  }
}
