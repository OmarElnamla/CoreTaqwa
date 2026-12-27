import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/settings_store.dart';
import '../data/auth_repository.dart';
import '../domain/auth_status.dart';

final authControllerProvider = NotifierProvider<AuthController, AuthStatus>(
  AuthController.new,
);

/// Restores the session once at start-up. The splash screen shows its state.
final startupProvider = FutureProvider<void>(
  (ref) => ref.read(authControllerProvider.notifier).restore(),
);

/// Holds the current [AuthStatus] and runs every account action.
class AuthController extends Notifier<AuthStatus> {
  AuthRepository get _repository => ref.read(authRepositoryProvider);

  @override
  AuthStatus build() {
    final changes = ref.watch(authRepositoryProvider).statusChanges;
    final subscription = changes.listen((status) => state = status);
    ref.onDispose(subscription.cancel);
    return const Restoring();
  }

  Future<void> restore() async {
    await _repository.initialize();
    state = _repository.currentStatus;
  }

  Future<void> startGuest() async {
    await _repository.startGuest();
    await _finishOnboarding();
  }

  Future<void> logIn({required String email, required String password}) async {
    await _repository.logIn(email: email, password: password);
    await _finishOnboarding();
  }

  Future<void> sendCode(CodePurpose purpose, String email) async {
    switch (purpose) {
      case CodePurpose.signUp:
        await _repository.sendSignUpCode(email);
      case CodePurpose.resetPassword:
        await _repository.sendResetCode(email);
    }
    ref
        .read(pendingCodeProvider.notifier)
        .set(PendingCode(email: email, purpose: purpose));
  }

  Future<void> verifyCode(PendingCode pending, String code) async {
    switch (pending.purpose) {
      case CodePurpose.signUp:
        await _repository.verifySignUpCode(email: pending.email, code: code);
      case CodePurpose.resetPassword:
        await _repository.verifyResetCode(email: pending.email, code: code);
        await _finishOnboarding();
    }
  }

  Future<void> setPassword(String password) =>
      _repository.setPassword(password);

  Future<void> logOut() => _repository.logOut();

  /// Also how a guest leaves: nobody could ever open that session again.
  /// Returns false if the user closed Google's dialog.
  Future<bool> deleteAccount({String? password}) async {
    if (!await _repository.deleteAccount(password: password)) return false;
    await ref.read(settingsStoreProvider).write(SettingKey.pendingProgress, '');
    return true;
  }

  bool get hasGoogle => _repository.hasGoogle;

  Future<void> continueWithGoogle({bool leaveGuest = false}) async {
    await _repository.continueWithGoogle(leaveGuest: leaveGuest);
    if (_repository.currentStatus is Registered) await _finishOnboarding();
  }

  Future<void> _finishOnboarding() =>
      ref.read(settingsStoreProvider).write(SettingKey.onboardingDone, 'true');
}

enum CodePurpose { signUp, resetPassword }

/// A code that was sent and is waiting to be typed.
class PendingCode {
  const PendingCode({required this.email, required this.purpose});

  final String email;
  final CodePurpose purpose;
}

final pendingCodeProvider = NotifierProvider<PendingCodeNotifier, PendingCode?>(
  PendingCodeNotifier.new,
);

class PendingCodeNotifier extends Notifier<PendingCode?> {
  @override
  PendingCode? build() => null;

  void set(PendingCode pending) => state = pending;
}

/// Watching this reloads data when another user logs in.
final currentUserIdProvider = Provider<String?>(
  (ref) => ref.watch(authControllerProvider.select((status) => status.userId)),
);
