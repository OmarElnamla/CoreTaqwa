import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/core/settings/settings_store.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

const _guest = Guest('guest-id');
const _member = Registered('member-id', email: 'member@example.com');

void main() {
  testInBothLanguages('onboarding creates a guest and opens Home', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language);
    await app.start(onboardingDone: false);
    expect(find.text(app.l10n.onboardingLanguageTitle), findsOneWidget);
    expect(app.auth.calls, isNot(contains('startGuest')));

    await app.tap(app.l10n.commonNext);
    await app.tap(app.l10n.commonNext);
    expect(find.text(app.l10n.onboardingConsent), findsOneWidget);
    await app.tap(app.l10n.onboardingStart);

    expect(find.text(app.l10n.homeEmpty), findsOneWidget);
    expect(app.settings.read(SettingKey.onboardingDone), 'true');
  });

  testInBothLanguages('onboarding offline shows a message, then works', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language);
    await app.start(onboardingDone: false);
    await app.tap(app.l10n.commonNext);
    await app.tap(app.l10n.commonNext);
    app.auth.nextFailure = const OfflineFailure();
    await app.tap(app.l10n.onboardingStart);
    expect(find.text(app.l10n.errorOffline), findsOneWidget);

    await app.tap(app.l10n.onboardingStart);
    expect(find.text(app.l10n.homeEmpty), findsOneWidget);
  });

  testInBothLanguages('main screens show a guest the right content', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: _guest);
    await app.start();
    final expected = language == AppLanguage.arabic
        ? TextDirection.rtl
        : TextDirection.ltr;

    expect(find.text(app.l10n.homeEmpty), findsOneWidget);
    expect(app.directionOf(find.text(app.l10n.homeEmpty)), expected);
    await app.tap(app.l10n.navLearning);
    expect(find.text(app.l10n.learningEmpty), findsOneWidget);
    await app.tap(app.l10n.navCreate);
    expect(find.text(app.l10n.createGuestTitle), findsOneWidget);
    await app.tap(app.l10n.navProfile);
    expect(find.text(app.l10n.profileGuest), findsOneWidget);
    expect(app.auth.calls, ['initialize']);
  });

  testInBothLanguages('a guest creates an account and a nickname', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: _guest);
    await app.start();
    await app.tap(app.l10n.navCreate);
    await app.tap(app.l10n.authCreateAccount);
    expect(find.text(app.l10n.authEmailHidden), findsOneWidget);

    await app.type(app.l10n.authEmail, 'new@example.com');
    await app.tap(app.l10n.authSendCode);
    expect(find.text('new@example.com'), findsOneWidget);

    await app.type(app.l10n.authCode, '000000');
    await app.tap(app.l10n.authVerify);
    expect(find.text(app.l10n.authInvalidCode), findsOneWidget);
    expect(find.text('000000'), findsNothing);

    await app.type(app.l10n.authCode, '١٢٣٤٥٦');
    await app.tap(app.l10n.authVerify);
    expect(find.text(app.l10n.authSetPassword), findsOneWidget);

    await app.type(app.l10n.authPassword, 'weak');
    await app.tap(app.l10n.commonSave);
    expect(find.text(app.l10n.authWeakPassword), findsOneWidget);
    await app.type(app.l10n.authPassword, 'Passw0rdOne');
    await app.tap(app.l10n.commonSave);

    expect(find.text(app.l10n.nicknameIntro), findsOneWidget);
    await app.type(app.l10n.nicknameTitle, 'Amal_1');
    await app.tap(app.l10n.commonSave);
    expect(app.profiles.nicknames, {'guest-id': 'Amal_1'});
    expect(find.text('Amal_1'), findsOneWidget);
    expect(find.text('new@example.com'), findsOneWidget);
  });

  testInBothLanguages('an email that has an account leads to login', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: _guest);
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.authCreateAccount);
    await app.type(app.l10n.authEmail, FakeAuthRepository.existingEmail);
    await app.tap(app.l10n.authSendCode);
    expect(find.text(app.l10n.authEmailTaken), findsOneWidget);
    await app.tap(app.l10n.authLogIn);
    expect(find.text(app.l10n.authForgotPassword), findsOneWidget);
  });

  testInBothLanguages('a guest is warned before logging in', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: _guest);
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.authLogIn);
    await app.type(app.l10n.authEmail, FakeAuthRepository.existingEmail);
    await app.type(app.l10n.authPassword, FakeAuthRepository.existingPassword);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.warnTransferTitle), findsOneWidget);

    await app.tap(app.l10n.commonCancel);
    expect(app.auth.currentStatus, _guest);
    expect(app.auth.calls, isNot(contains('logIn')));

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    await app.tap(app.l10n.warnTransferContinue);
    expect(app.auth.currentStatus, isA<Registered>());
    expect(find.text(app.l10n.homeEmpty), findsOneWidget);

    // The Profile tab must not remember the login page it was left on.
    await app.tap(app.l10n.navProfile);
    expect(find.text(app.l10n.authLogOut), findsOneWidget);
  });

  testInBothLanguages('a guest is warned before leaving the session', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: _guest);
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.profileLeaveGuest);
    expect(find.text(app.l10n.warnLeaveBody), findsOneWidget);
    await app.tap(app.l10n.commonCancel);
    expect(app.auth.currentStatus, _guest);

    await app.tap(app.l10n.profileLeaveGuest);
    // Offline nothing can be deleted, so the guest stays.
    app.settings.values[SettingKey.pendingProgress] = 'seconds';
    app.auth.nextFailure = const OfflineFailure();
    await app.tap(app.l10n.warnLeaveConfirm);
    expect(find.text(app.l10n.errorOffline), findsOneWidget);
    expect(app.auth.currentStatus, _guest);
    expect(app.settings.values[SettingKey.pendingProgress], 'seconds');

    await app.tap(app.l10n.profileLeaveGuest);
    await app.tap(app.l10n.warnLeaveConfirm);
    expect(find.text(app.l10n.welcomeTitle), findsOneWidget);
    expect(app.auth.calls, contains('deleteAccount'));
    expect(app.auth.calls, isNot(contains('startGuest')));
    expect(app.settings.values[SettingKey.pendingProgress], isEmpty);
  });

  testInBothLanguages('a user deletes the account with the password', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: _member);
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.deleteAccountTitle);
    expect(find.text(app.l10n.deleteAccountCourses), findsOneWidget);

    await app.tap(app.l10n.deleteAccountConfirm);
    expect(find.text(app.l10n.authPasswordRequired), findsOneWidget);
    expect(app.auth.calls, isNot(contains('deleteAccount')));

    await app.type(app.l10n.authPassword, 'wrong');
    await app.tap(app.l10n.deleteAccountConfirm);
    expect(find.text(app.l10n.authWrongCredentials), findsOneWidget);
    expect(app.auth.currentStatus, _member);

    await app.type(app.l10n.authPassword, FakeAuthRepository.existingPassword);
    await app.tap(app.l10n.deleteAccountConfirm);
    expect(find.text(app.l10n.welcomeTitle), findsOneWidget);
    expect(find.text(app.l10n.deleteAccountDone), findsOneWidget);
  });

  testInBothLanguages('log out, a wrong password, then log in', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: _member);
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.authLogOut);
    await app.tap(app.l10n.authLogOut);
    expect(find.text(app.l10n.welcomeTitle), findsOneWidget);

    await app.tap(app.l10n.authLogIn);
    await app.type(app.l10n.authEmail, FakeAuthRepository.existingEmail);
    await app.type(app.l10n.authPassword, 'wrong');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.authWrongCredentials), findsOneWidget);

    await app.type(app.l10n.authPassword, FakeAuthRepository.existingPassword);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.homeEmpty), findsOneWidget);
  });

  testInBothLanguages('reset a forgotten password', (tester, language) async {
    final app = TestApp(tester, language);
    await app.start();
    await app.tap(app.l10n.authLogIn);
    await app.tap(app.l10n.authForgotPassword);
    await app.type(app.l10n.authEmail, FakeAuthRepository.existingEmail);
    await app.tap(app.l10n.authSendCode);
    expect(find.text(app.l10n.authResetCodeSentTo), findsOneWidget);
    await app.type(app.l10n.authCode, FakeAuthRepository.validCode);
    await app.tap(app.l10n.authVerify);
    expect(find.text(app.l10n.authNewPassword), findsOneWidget);
    await app.type(app.l10n.authPassword, 'Passw0rdTwo');
    await app.tap(app.l10n.commonSave);
    expect(find.text(app.l10n.homeEmpty), findsOneWidget);
  });

  testInBothLanguages('a new code can be requested after a minute', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: _guest);
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.authCreateAccount);
    await app.type(app.l10n.authEmail, 'new@example.com');
    await app.tap(app.l10n.authSendCode);
    expect(find.text(app.l10n.authResend), findsNothing);
    await tester.pump(const Duration(seconds: 61));
    await app.tap(app.l10n.authResend);
    expect(
      app.auth.calls.where((call) => call == 'sendSignUpCode'),
      hasLength(2),
    );
    expect(find.text(app.l10n.authCodeResent), findsOneWidget);
  });

  testInBothLanguages('a taken nickname is explained', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: _member);
    app.profiles.nicknames['someone-else'] = 'Badr';
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.profileNoNickname);
    await app.type(app.l10n.nicknameTitle, 'Badr');
    await app.tap(app.l10n.commonSave);
    expect(find.text(app.l10n.nicknameTaken), findsOneWidget);
  });

  testInBothLanguages('the profile recovers from being offline', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: _member);
    app.profiles.nicknames['member-id'] = 'Amal_1';
    app.profiles.nextFailure = const OfflineFailure();
    await app.start();
    await app.tap(app.l10n.navProfile);
    expect(find.text(app.l10n.errorOffline), findsOneWidget);
    await tester.tap(find.byTooltip(app.l10n.commonRetry));
    await tester.pumpAndSettle();
    expect(find.text('Amal_1'), findsOneWidget);
  });

  testInBothLanguages('an ended session is explained', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: _member);
    await app.start();
    app.auth.emit(const NoSession(expired: true));
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.errorSessionExpired), findsOneWidget);
    expect(find.text(app.l10n.welcomeTitle), findsOneWidget);
  });

  testInBothLanguages('a start-up failure can be retried', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: _guest);
    app.auth.nextFailure = const UnexpectedFailure();
    await app.start();
    expect(find.text(app.l10n.errorUnexpected), findsOneWidget);
    await app.tap(app.l10n.commonRetry);
    expect(find.text(app.l10n.homeEmpty), findsOneWidget);
  });

  testInBothLanguages('screens survive 200% text size', (
    tester,
    language,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = TestApp(tester, language, status: _guest);
    await app.start();
    for (final tab in [
      app.l10n.navLearning,
      app.l10n.navCreate,
      app.l10n.navProfile,
    ]) {
      await app.tap(tab);
    }
    await app.tap(app.l10n.profileLeaveGuest);
    // An overflow would have failed the test by itself.
    expect(find.text(app.l10n.warnLeaveTitle), findsOneWidget);
  });

  testInBothLanguages('deleting an account survives 200% text size', (
    tester,
    language,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = TestApp(tester, language, status: _member);
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.deleteAccountTitle);
    await app.tap(app.l10n.deleteAccountConfirm);
    expect(find.text(app.l10n.authPasswordRequired), findsOneWidget);
  });

  testWidgets('switching language changes text and direction at once', (
    tester,
  ) async {
    final app = TestApp(tester, AppLanguage.english, status: _guest);
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.languageArabic);
    final arabic = lookupAppLocalizations(const Locale('ar'));
    expect(find.text(arabic.profileGuest), findsOneWidget);
    expect(app.directionOf(find.text(arabic.profileGuest)), TextDirection.rtl);
    expect(app.settings.read(SettingKey.language), 'ar');
  });
}
