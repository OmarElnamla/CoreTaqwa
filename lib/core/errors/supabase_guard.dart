import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_failure.dart';

/// Runs a Supabase call and converts any error to an [AppFailure].
Future<T> guardSupabase<T>(
  Future<T> Function() call, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  try {
    return await call().timeout(timeout);
  } catch (error, stackTrace) {
    Error.throwWithStackTrace(mapSupabaseError(error), stackTrace);
  }
}

@visibleForTesting
AppFailure mapSupabaseError(Object error) => switch (error) {
  AppFailure() => error,
  SocketException() ||
  TimeoutException() ||
  ClientException() => const OfflineFailure(),
  // Without a status code, no answer arrived. With one, the server failed.
  AuthRetryableFetchException(statusCode: null) => const OfflineFailure(),
  AuthWeakPasswordException() => const ValidationFailure(
    ValidationReason.weakPassword,
  ),
  AuthSessionMissingException() => const SessionExpiredFailure(),
  AuthException() => _mapAuth(error),
  PostgrestException() => _mapDatabase(error),
  _ => _unexpected(error),
};

AppFailure _mapAuth(AuthException error) => switch (error.code) {
  'email_exists' ||
  'user_already_exists' => const ValidationFailure(ValidationReason.emailTaken),
  // Supabase uses one code for both wrong and expired codes.
  'otp_expired' => const ValidationFailure(ValidationReason.invalidCode),
  'invalid_credentials' => const ValidationFailure(
    ValidationReason.wrongCredentials,
  ),
  'email_address_invalid' ||
  'validation_failed' => const ValidationFailure(ValidationReason.invalidEmail),
  'over_request_rate_limit' ||
  'over_email_send_rate_limit' => const RateLimitedFailure(),
  'session_not_found' ||
  'session_expired' ||
  'session_missing' ||
  'refresh_token_not_found' ||
  'refresh_token_already_used' ||
  'user_not_found' ||
  'bad_jwt' => const SessionExpiredFailure(),
  _ when error.statusCode == '429' => const RateLimitedFailure(),
  _ => _unexpected(error),
};

AppFailure _mapDatabase(PostgrestException error) => switch (error.code) {
  '42501' => const PermissionFailure(),
  'PGRST301' || 'PGRST303' => const SessionExpiredFailure(),
  _ => _unexpected(error),
};

AppFailure _unexpected(Object error) {
  // Type and code only: messages can contain an email address.
  if (kDebugMode) {
    final code = switch (error) {
      AuthException(:final code, :final statusCode) => '$statusCode $code',
      PostgrestException(:final code) => code,
      _ => '',
    };
    debugPrint('Unexpected error: ${error.runtimeType} $code');
  }
  return const UnexpectedFailure();
}
