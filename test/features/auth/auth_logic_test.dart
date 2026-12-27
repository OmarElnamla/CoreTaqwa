import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/settings_store.dart';
import 'package:coretaqwa/features/auth/data/auth_repository.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/auth/domain/auth_validation.dart';
import 'package:coretaqwa/features/auth/presentation/auth_controller.dart';
import 'package:coretaqwa/features/profile/domain/nickname.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

import '../../helpers/fakes.dart';

void main() {
  group('statusForUser', () {
    AuthStatus status(User? user, {bool resetting = false}) =>
        statusForUser(user, resettingPassword: resetting, expired: false);
    User user({
      bool anonymous = false,
      Map<String, dynamic>? metadata,
      List<String> providers = const ['email'],
    }) => User(
      id: 'id',
      appMetadata: {'providers': providers},
      userMetadata: metadata,
      aud: 'authenticated',
      createdAt: '2026-01-01T00:00:00Z',
      email: anonymous ? null : 'a@example.com',
      isAnonymous: anonymous,
    );

    test('no user', () => expect(status(null), isA<NoSession>()));
    test('anonymous user is a guest', () {
      expect(status(user(anonymous: true)), const Guest('id'));
    });
    test('verified without a password must choose one', () {
      expect(
        status(user()),
        isA<PasswordPending>().having((s) => s.isReset, 'isReset', false),
      );
    });
    test('complete account is registered', () {
      expect(status(user(metadata: {'password_set': true})), isA<Registered>());
    });
    test('a Google account needs no password', () {
      expect(
        status(user(providers: ['google'])),
        isA<Registered>().having((s) => s.hasPassword, 'hasPassword', false),
      );
      expect(
        status(
          user(
            providers: ['email', 'google'],
            metadata: {'password_set': true},
          ),
        ),
        isA<Registered>().having((s) => s.hasPassword, 'hasPassword', true),
      );
    });
    test('a reset in progress must choose a new password', () {
      expect(
        status(user(metadata: {'password_set': true}), resetting: true),
        isA<PasswordPending>().having((s) => s.isReset, 'isReset', true),
      );
    });
  });

  group('AuthController', () {
    late FakeAuthRepository repository;
    late FakeSettingsStore settings;
    late ProviderContainer container;

    void setUpWith(AuthStatus status) {
      repository = FakeAuthRepository(status);
      settings = FakeSettingsStore();
      container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(repository),
          settingsStoreProvider.overrideWithValue(settings),
        ],
        retry: (_, _) => null,
      );
      addTearDown(container.dispose);
      container.listen(authControllerProvider, (_, _) {});
    }

    AuthController controller() =>
        container.read(authControllerProvider.notifier);
    Future<AuthStatus> settledStatus() async {
      await pumpEventQueue();
      return container.read(authControllerProvider);
    }

    test('restoring a saved guest never creates a new one', () async {
      setUpWith(const Guest('saved'));
      await controller().restore();
      expect(await settledStatus(), const Guest('saved'));
      expect(repository.calls, isNot(contains('startGuest')));
    });

    test('restoring without a session does not create a guest', () async {
      setUpWith(const NoSession());
      await controller().restore();
      expect(await settledStatus(), isA<NoSession>());
      expect(repository.calls, isNot(contains('startGuest')));
    });

    test('upgrading a guest keeps the user ID', () async {
      setUpWith(const Guest('same-id'));
      await controller().restore();
      await controller().sendCode(CodePurpose.signUp, 'new@example.com');
      final pending = container.read(pendingCodeProvider)!;
      await controller().verifyCode(pending, FakeAuthRepository.validCode);
      expect(await settledStatus(), isA<PasswordPending>());
      await controller().setPassword('Passw0rdOne');
      final status = await settledStatus();
      expect(status, isA<Registered>());
      expect(status.userId, 'same-id');
    });

    test('a failed code request leaves nothing pending', () async {
      setUpWith(const Guest('id'));
      await expectLater(
        controller().sendCode(
          CodePurpose.signUp,
          FakeAuthRepository.existingEmail,
        ),
        throwsA(isA<ValidationFailure>()),
      );
      expect(container.read(pendingCodeProvider), isNull);
    });

    test('a failed login keeps the guest session', () async {
      setUpWith(const Guest('id'));
      await controller().restore();
      await expectLater(
        controller().logIn(email: 'x@example.com', password: 'wrong'),
        throwsA(isA<ValidationFailure>()),
      );
      expect(await settledStatus(), const Guest('id'));
    });

    test('onboarding is not finished when creating a guest fails', () async {
      setUpWith(const NoSession());
      repository.nextFailure = const OfflineFailure();
      await expectLater(
        controller().startGuest(),
        throwsA(isA<OfflineFailure>()),
      );
      expect(settings.read(SettingKey.onboardingDone), isNull);
    });
  });

  group('AuthValidation', () {
    test('email', () {
      expect(AuthValidation.email(' A@example.com '), isNull);
      for (final bad in ['', 'a', 'a@b', 'a b@c.com', '@c.com']) {
        expect(AuthValidation.email(bad), ValidationReason.invalidEmail);
      }
      expect(AuthValidation.normalizeEmail(' A@Example.com '), 'a@example.com');
    });
    test('password', () {
      expect(AuthValidation.password('abcdefg1'), isNull);
      for (final bad in ['abc1', 'abcdefgh', '12345678', 'كلمةمرور1234']) {
        expect(AuthValidation.password(bad), ValidationReason.weakPassword);
      }
      expect(AuthValidation.password('a1' * 37), ValidationReason.weakPassword);
    });
    test('code accepts Arabic digits, spaces and direction marks', () {
      expect(AuthValidation.normalizeCode('١٢٣ ٤٥٦'), '123456');
      expect(AuthValidation.normalizeCode('\u200f۱۲۳456'), '123456');
    });
  });

  test('nickname format matches the database rule', () {
    for (final good in ['abc', 'Amal_1', 'أحمد', 'سارة٢٣', 'a' * 20]) {
      expect(Nickname.validate(good), isNull, reason: good);
    }
    for (final bad in ['ab', 'a' * 21, 'two words', 'a@b.com', 'مُحمد', '']) {
      expect(Nickname.validate(bad), isNotNull, reason: bad);
    }
  });
}
