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
}
