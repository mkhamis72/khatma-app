/// Query parameters of the web version's URL.
///
/// Invite links used to look like `…/khatma-app/?code=ABC234`, but Supabase
/// also returns from Google sign-in with `?code=<long id>`. So invites now use
/// `?invite=`, short `code` values are still read as invites, and only long
/// ones are treated as a sign-in result.
library;

const _maxInviteLength = 10;

/// The khatma invite code in [url], if any.
String? inviteCodeFrom(Uri url) {
  final invite = url.queryParameters['invite'];
  if (invite != null && invite.isNotEmpty) return invite;
  final code = url.queryParameters['code'];
  if (code != null && code.isNotEmpty && code.length <= _maxInviteLength) {
    return code;
  }
  return null;
}

/// Whether [url] is a return from a Supabase sign-in (not an invite).
bool isAuthReturn(Uri url) {
  final fragment = Uri.splitQueryString(url.fragment);
  bool has(String key) =>
      url.queryParameters.containsKey(key) || fragment.containsKey(key);
  final code = url.queryParameters['code'];
  return has('access_token') ||
      (code != null && code.length > _maxInviteLength) ||
      has('error_code') ||
      has('error_description');
}

/// Where Google sign-in should come back to: this page, keeping the invite.
Uri signInReturnUrl(Uri current) {
  final invite = inviteCodeFrom(current);
  final page = Uri(
    scheme: current.scheme,
    host: current.host,
    port: current.hasPort ? current.port : null,
    path: current.path,
  );
  return invite == null
      ? page
      : page.replace(queryParameters: {'invite': invite});
}
