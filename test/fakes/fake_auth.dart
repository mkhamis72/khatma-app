import 'package:khatma/data/auth_service.dart';

class FakeAuthService extends AuthService {
  FakeAuthService({String? signedInAs}) : _name = signedInAs;

  String? _name;
  bool failNext = false;

  @override
  bool get isSignedIn => _name != null;

  @override
  String? get displayName => _name;

  @override
  Future<void> signInAsGuest(String name) async {
    if (failNext) throw Exception('offline');
    _name = name.trim();
    notifyListeners();
  }

  @override
  Future<void> updateDisplayName(String name) async {
    _name = name.trim();
    notifyListeners();
  }
}
