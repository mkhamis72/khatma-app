import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/core/web/web_links.dart';

void main() {
  const base = 'https://mkhamis72.github.io/khatma-app/';

  test('reads invites from new and old links', () {
    expect(inviteCodeFrom(Uri.parse('$base?invite=ABC234')), 'ABC234');
    expect(inviteCodeFrom(Uri.parse('$base?code=ABC234')), 'ABC234');
    expect(inviteCodeFrom(Uri.parse(base)), isNull);
  });

  test('a sign-in code is not an invite, and vice versa', () {
    final signIn = Uri.parse(
      '$base?invite=ABC234&code=0b8f2c1e-5d0a-4c55-9a43-2f1d8f9e6a10',
    );
    expect(inviteCodeFrom(signIn), 'ABC234');
    expect(isAuthReturn(signIn), isTrue);
    expect(isAuthReturn(Uri.parse('$base?code=ABC234')), isFalse);
    expect(isAuthReturn(Uri.parse('$base#access_token=x&type=bearer')), isTrue);
    expect(isAuthReturn(Uri.parse('$base?error_code=otp_expired')), isTrue);
    expect(isAuthReturn(Uri.parse('$base#/')), isFalse);
  });

  test('Google sign-in returns to the same invite', () {
    expect(
      signInReturnUrl(Uri.parse('$base?code=ABC234#/')).toString(),
      '$base?invite=ABC234',
    );
    expect(signInReturnUrl(Uri.parse('$base#/')).toString(), base);
  });
}
