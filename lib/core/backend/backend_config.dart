/// Supabase project the app talks to.
///
/// The anon (publishable) key is meant to ship inside the app: it only
/// grants what the database's row level security policies allow. It can be
/// overridden at build time with --dart-define, e.g. for a test project.
abstract final class BackendConfig {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://mmxexrkxogiklmjqqqqk.supabase.co',
  );

  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1teGV4cmt4b2dpa2xtanFxcXFrIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYxMTg0MTQsImV4cCI6MjExMTY5NDQxNH0.j50oAXhax3itgfFH80SEOgINv0gUFoClKr_U0hJVoOU',
  );

  /// The web version (for iPhones and anyone without the Android app).
  /// Invite links open it with ?invite=XXXXXX (older links: ?code=).
  static const webAppUrl = 'https://mkhamis72.github.io/khatma-app/';

  /// Privacy policy page (served with the web version).
  static const privacyUrl = '${webAppUrl}privacy.html';

  /// User guide PDF (served with the web version).
  static const guideUrl = '${webAppUrl}guide.pdf';

  /// Short download pages: they always serve the newest build.
  static const androidUrl = '${webAppUrl}android';
  static const iphoneUrl = '${webAppUrl}iphone';

  /// The release CI replaces on every merge (read to offer updates).
  static const latestReleaseApi =
      'https://api.github.com/repos/mkhamis72/khatma-app/releases/tags/latest';

  /// Android test builds.
  static const androidDownloadUrl =
      'https://github.com/mkhamis72/khatma-app/releases/latest';

  /// OAuth "Web application" client id from Google Cloud (public; the
  /// secret lives only in Supabase). Google sign-in is hidden if empty.
  static const googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '588360043380-uv9i8vtri9hnuksqt8fgr1jpfh0uf13a.apps.googleusercontent.com',
  );

  /// Sign-in with an email code. Needs the email template and SMTP set up
  /// in Supabase (docs/email-login-setup.md).
  static const emailLogin = bool.fromEnvironment(
    'EMAIL_LOGIN',
    defaultValue: true,
  );

  /// The Google Play build (made with --dart-define=STORE=play). Play's
  /// payments policy doesn't allow links to outside payment methods for
  /// donations to an individual developer, so that build asks only for
  /// dua and sharing; the downloadable APK and the web version also show
  /// the ways to donate.
  static const playStore = String.fromEnvironment('STORE') == 'play';
}
