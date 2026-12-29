import 'package:flutter/foundation.dart';

/// Values passed at build time with `--dart-define-from-file=config/env.json`.
///
/// They end up inside the app, so they must never contain a secret.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// The public contact address in the privacy policy and terms.
  static const supportEmail = String.fromEnvironment('SUPPORT_EMAIL');

  /// The Google client ID of type "Web application". It is public. Empty hides
  /// "Continue with Google".
  static const googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );

  /// A release build for testers, before the owner has chosen a contact address.
  /// Never set this for Google Play.
  static const isTestBuild = bool.fromEnvironment('TEST_BUILD');

  /// Shown in test builds until the owner has chosen an address.
  static const missingSupportEmail = 'support-email-not-set@example.invalid';

  /// Stops the app early when the config is missing or holds the wrong key.
  static void validate({
    String url = supabaseUrl,
    String key = supabasePublishableKey,
    String email = supportEmail,
    String googleClientId = googleWebClientId,
    bool isRelease = kReleaseMode,
    bool isTest = isTestBuild,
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
    // Refuses the client secret, which is easily copied by mistake.
    if (googleClientId.isNotEmpty &&
        !googleClientId.endsWith('.apps.googleusercontent.com')) {
      throw StateError('GOOGLE_WEB_CLIENT_ID must be a client ID.');
    }
    if (!isRelease) return;
    if (!url.startsWith('https://')) {
      throw StateError('A release build needs the hosted https SUPABASE_URL.');
    }
    if (isTest) return;
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(email) ||
        RegExp(r'[@.](example|invalid|test)\b').hasMatch(email)) {
      throw StateError('A release build needs a real SUPPORT_EMAIL.');
    }
  }
}
