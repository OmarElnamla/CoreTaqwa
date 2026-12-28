import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/core/settings/settings_store.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

const _guest = Guest('guest-id');
const _newEmail = 'new@example.com';

void main() {
  Future<TestApp> openProfile(
    WidgetTester tester,
    AppLanguage language, {
    AuthStatus status = _guest,
  }) async {
    final app = TestApp(tester, language, status: status);
    app.auth.hasGoogle = true;
    await app.start();
    await app.tap(app.l10n.navProfile);
    return app;
  }

  testInBothLanguages('a guest becomes a Google account', (
    tester,
    language,
  ) async {
    final app = await openProfile(tester, language);
    await app.tap(app.l10n.authCreateAccount);

    // Closing Google's dialog changes nothing and is not an error.
    await app.tap(app.l10n.authGoogle);
    expect(app.auth.currentStatus, _guest);
    expect(find.text(app.l10n.authGoogle), findsOneWidget);

    app.auth.nextFailure = const ValidationFailure(
      ValidationReason.googleFailed,
    );
    await app.tap(app.l10n.authGoogle);
    expect(find.text(app.l10n.authGoogleFailed), findsOneWidget);

    app.auth.googleEmail = _newEmail;
    await app.tap(app.l10n.authGoogle);
    expect(app.auth.currentStatus.userId, 'guest-id');
    await app.tap(app.l10n.navProfile);
    expect(find.text(_newEmail), findsOneWidget);
  });

  testInBothLanguages('a guest is warned before joining a Google account', (
    tester,
    language,
  ) async {
    final app = await openProfile(tester, language);
    app.auth.googleEmail = FakeAuthRepository.existingEmail;
    await app.tap(app.l10n.authLogIn);
    await app.tap(app.l10n.authGoogle);
    expect(find.text(app.l10n.warnTransferGoogleBody), findsOneWidget);
    await app.tap(app.l10n.commonCancel);
    expect(app.auth.currentStatus, _guest);
    expect(find.text(app.l10n.authGoogleTaken), findsNothing);

    await app.tap(app.l10n.authGoogle);
    await app.tap(app.l10n.warnTransferContinue);
    expect(app.auth.currentStatus.userId, 'member-id');
  });

  testInBothLanguages('the first launch shows the terms next to Google', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language);
    app.auth
      ..hasGoogle = true
      ..googleEmail = _newEmail;
    await app.start(onboardingDone: false);
    await app.tap(app.l10n.onboardingHaveAccount);
    await app.tap(app.l10n.onboardingConsent);
    expect(find.text(app.l10n.legalPrivacy), findsOneWidget);
    await app.back();
    await app.tap(app.l10n.onboardingHaveAccount);
    await app.tap(app.l10n.authGoogle);
    expect(app.auth.currentStatus.userId, 'google-id');
    expect(app.settings.values[SettingKey.onboardingDone], 'true');
    expect(app.auth.calls, isNot(contains('startGuest')));
  });

  testInBothLanguages('the terms also open after logging out', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language);
    app.auth.hasGoogle = true;
    await app.start();
    await app.tap(app.l10n.authLogIn);
    await app.tap(app.l10n.onboardingConsent);
    expect(find.text(app.l10n.legalPrivacy), findsOneWidget);
    await app.back();
    expect(find.text(app.l10n.welcomeTitle), findsOneWidget);
  });

  testInBothLanguages('a Google user deletes the account without a password', (
    tester,
    language,
  ) async {
    const user = Registered('g', email: _newEmail, hasPassword: false);
    final app = await openProfile(tester, language, status: user);
    await app.tap(app.l10n.deleteAccountTitle);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text(app.l10n.deleteAccountGoogle), findsOneWidget);

    await app.tap(app.l10n.deleteAccountConfirm);
    expect(app.auth.currentStatus, user, reason: 'the dialog was closed');

    app.auth.googleEmail = 'other@example.com';
    await app.tap(app.l10n.deleteAccountConfirm);
    expect(find.text(app.l10n.authGoogleWrong), findsOneWidget);
    expect(app.auth.currentStatus, user);

    app.auth.googleEmail = _newEmail;
    await app.tap(app.l10n.deleteAccountConfirm);
    expect(find.text(app.l10n.deleteAccountDone), findsOneWidget);
  });

  testInBothLanguages('without a client ID there is no Google button', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language);
    await app.start();
    await app.tap(app.l10n.authLogIn);
    expect(find.text(app.l10n.authGoogle), findsNothing);
    expect(find.text(app.l10n.authOr), findsNothing);
  });

  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testInBothLanguages('Google button with large text, ${theme.name}', (
      tester,
      language,
    ) async {
      final semantics = tester.ensureSemantics();
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = TestApp(tester, language);
      app.settings.values[SettingKey.themeMode] = theme.name;
      app.auth.hasGoogle = true;
      await app.start();
      await app.tap(app.l10n.authLogIn);
      await tester.ensureVisible(find.text(app.l10n.onboardingConsent));
      await tester.pumpAndSettle();
      // Away from a button that is half scrolled out, which looks too small.
      await tester.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, 60),
      );
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  }
}
