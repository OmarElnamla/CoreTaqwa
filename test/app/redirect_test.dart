import 'package:coretaqwa/app/routes.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? go(AuthStatus status, String path, {bool onboarded = true}) =>
      redirectFor(status: status, onboardingDone: onboarded, path: path);

  const guest = Guest('id');
  const member = Registered('id', email: 'a@example.com');

  test('nothing opens before the session is restored', () {
    expect(go(const Restoring(), Routes.home), Routes.splash);
    expect(go(const Restoring(), Routes.splash), isNull);
  });

  test('without a session, only the entry screens open', () {
    const none = NoSession();
    expect(go(none, Routes.home, onboarded: false), Routes.onboarding);
    expect(go(none, Routes.home), Routes.welcome);
    expect(go(none, Routes.welcomeLogIn), isNull);
    expect(go(none, Routes.onboardingLogIn, onboarded: false), isNull);
    expect(go(none, Routes.profileSignUp), Routes.welcome);
  });

  test('an account without a password must set one', () {
    const pending = PasswordPending('id', isReset: false);
    expect(go(pending, Routes.home), Routes.setPassword);
    expect(go(pending, Routes.setPassword), isNull);
  });

  test('a guest enters the app and cannot open the nickname screen', () {
    expect(go(guest, Routes.splash), Routes.home);
    expect(go(guest, Routes.onboarding), Routes.home);
    expect(go(guest, Routes.profileSignUp), isNull);
    expect(go(guest, Routes.profileLogIn), isNull);
    expect(go(guest, Routes.nickname), Routes.profile);
    expect(go(guest, Routes.deleteAccount), Routes.profile);
    expect(go(guest, Routes.applications), Routes.profile);
  });

  test('a registered user leaves the account screens', () {
    expect(go(member, Routes.splash), Routes.home);
    expect(go(member, Routes.profileLogIn), Routes.home);
    expect(go(member, '${Routes.profileSignUp}/${Routes.code}'), Routes.home);
    expect(go(member, Routes.nickname), isNull);
    expect(go(member, Routes.deleteAccount), isNull);
    expect(go(member, Routes.create), isNull);
  });
}
