import 'dart:io';

import 'package:coretaqwa/core/config/env.dart';
import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/errors/supabase_guard.dart';
import 'package:coretaqwa/features/profile/data/profile_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  Matcher validation(ValidationReason reason) =>
      isA<ValidationFailure>().having((f) => f.reason, 'reason', reason);

  group('mapSupabaseError', () {
    AppFailure auth(String code) =>
        mapSupabaseError(AuthApiException('message', code: code));

    test('connection problems are offline', () {
      expect(
        mapSupabaseError(const SocketException('x')),
        isA<OfflineFailure>(),
      );
      expect(
        mapSupabaseError(AuthRetryableFetchException()),
        isA<OfflineFailure>(),
      );
    });
    test('a server failure is not reported as offline', () {
      expect(
        mapSupabaseError(AuthRetryableFetchException(statusCode: '503')),
        isA<UnexpectedFailure>(),
      );
    });
    // These codes were seen in real answers from Supabase Auth.
    test('known auth codes', () {
      expect(auth('email_exists'), validation(ValidationReason.emailTaken));
      expect(auth('otp_expired'), validation(ValidationReason.invalidCode));
      expect(
        auth('invalid_credentials'),
        validation(ValidationReason.wrongCredentials),
      );
      expect(auth('over_email_send_rate_limit'), isA<RateLimitedFailure>());
      expect(auth('something_new'), isA<UnexpectedFailure>());
    });
    test('a refused database permission', () {
      const error = PostgrestException(message: 'x', code: '42501');
      expect(mapSupabaseError(error), isA<PermissionFailure>());
    });
  });

  test('nickname database errors are explained', () {
    AppFailure? map(String code, String message) =>
        nicknameFailure(PostgrestException(message: message, code: code));
    expect(map('23505', ''), validation(ValidationReason.nicknameTaken));
    expect(
      map('23514', 'violates check constraint "profiles_nickname_reserved"'),
      validation(ValidationReason.nicknameReserved),
    );
    expect(
      map('23514', 'violates check constraint "profiles_nickname_format"'),
      validation(ValidationReason.nicknameInvalid),
    );
    expect(map('42501', ''), isNull);
  });

  group('Env', () {
    const hosted = 'https://example.supabase.co';
    test('accepts a publishable key', () {
      expect(
        () => Env.validate(url: hosted, key: 'sb_publishable_x'),
        returnsNormally,
      );
    });
    test('refuses secret, legacy and missing keys', () {
      for (final key in ['sb_secret_x', 'eyJhbGciOi', '']) {
        expect(() => Env.validate(url: hosted, key: key), throwsStateError);
      }
    });
    test('refuses a Google client secret', () {
      void google(String id) => Env.validate(
        url: hosted,
        key: 'sb_publishable_x',
        googleClientId: id,
      );
      expect(() => google('1-a.apps.googleusercontent.com'), returnsNormally);
      expect(() => google(''), returnsNormally);
      expect(() => google('GOCSPX-secret'), throwsStateError);
    });
    test('a release needs https and a real support address', () {
      void release({
        String url = hosted,
        String email = 'help@some-domain.com',
      }) => Env.validate(
        url: url,
        key: 'sb_publishable_x',
        email: email,
        isRelease: true,
      );
      expect(release, returnsNormally);
      expect(() => release(url: 'http://10.0.2.2:54321'), throwsStateError);
      for (final email in ['', 'support', Env.missingSupportEmail]) {
        expect(() => release(email: email), throwsStateError, reason: email);
      }
    });
    test('a release for testers needs https, but no address yet', () {
      void tester(String url) => Env.validate(
        url: url,
        key: 'sb_publishable_x',
        email: '',
        isRelease: true,
        isTest: true,
      );
      expect(() => tester(hosted), returnsNormally);
      expect(() => tester('http://10.0.2.2:54321'), throwsStateError);
    });
  });
}
