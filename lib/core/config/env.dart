/// Values passed at build time with `--dart-define-from-file=config/env.json`.
///
/// They end up inside the app, so they must never contain a secret.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Stops the app early when the config is missing or holds the wrong key.
  static void validate({
    String url = supabaseUrl,
    String key = supabasePublishableKey,
  }) {
    if (url.isEmpty || key.isEmpty) {
      throw StateError(
        'Missing Supabase config. '
        'Run with --dart-define-from-file=config/env.json',
      );
    }
    // Refuses secret and old service_role keys, which bypass all security.
    if (!key.startsWith('sb_publishable_')) {
      throw StateError('SUPABASE_PUBLISHABLE_KEY must be a publishable key.');
    }
  }
}
