import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';
import '../domain/auth_status.dart';
import 'google_accounts.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final repository = SupabaseAuthRepository(ref.watch(googleAccountsProvider));
  ref.onDispose(repository.dispose);
  return repository;
});

/// Every method throws an [AppFailure] when it fails.
abstract interface class AuthRepository {
  /// Reads the saved session. Never creates a guest.
  Future<void> initialize();

  AuthStatus get currentStatus;
  Stream<AuthStatus> get statusChanges;

  Future<void> startGuest();

  Future<void> sendSignUpCode(String email);
  Future<void> verifySignUpCode({required String email, required String code});

  Future<void> sendResetCode(String email);
  Future<void> verifyResetCode({required String email, required String code});

  Future<void> setPassword(String password);
  Future<void> logIn({required String email, required String password});
  Future<void> logOut();

  /// Whether this build can use Google accounts.
  bool get hasGoogle;

  /// Creates an account or logs in. Does nothing if the user closes Google's
  /// dialog.
  ///
  /// A guest becomes the new account and keeps the progress. If the Google
  /// account already belongs to another user, this fails with
  /// [ValidationReason.googleAccountTaken]. Calling it again with [leaveGuest]
  /// then logs in to that user without asking Google twice.
  Future<void> continueWithGoogle({bool leaveGuest = false});

  /// Deletes the user and everything that belongs to them, then signs out.
  /// Returns false if the user closed Google's dialog.
  ///
  /// A registered user confirms with their [password], or with Google if they
  /// have none. Guests confirm nothing.
  Future<bool> deleteAccount({String? password});
}

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._google);

  final GoogleAccounts _google;
  final _changes = StreamController<AuthStatus>.broadcast();
  StreamSubscription<AuthState>? _subscription;

  /// Set after a reset code is accepted, until a new password is saved.
  bool _resettingPassword = false;
  bool _expired = false;

  /// The account of a guest who still has to accept losing the progress.
  GoogleToken? _takenAccount;

  GoTrueClient get _auth => Supabase.instance.client.auth;

  @override
  Future<void> initialize() => guardSupabase(() async {
    if (_subscription != null) return;
    Env.validate();
    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabasePublishableKey,
      // The app uses typed codes, never links.
      authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
      // Keeps emails and tokens out of the logs.
      debug: false,
    );
    _subscription = _auth.onAuthStateChange.listen(
      (change) {
        if (change.event == AuthChangeEvent.signedOut) {
          _resettingPassword = false;
          _expired = change.signOutReason != SignOutReason.userInitiated;
        }
        _changes.add(currentStatus);
      },
      // For example a token refresh while offline. The session is kept.
      onError: (Object _) {},
    );
  });

  @override
  Stream<AuthStatus> get statusChanges => _changes.stream;

  @override
  AuthStatus get currentStatus => statusForUser(
    _auth.currentUser,
    resettingPassword: _resettingPassword,
    expired: _expired,
  );

  @override
  Future<void> startGuest() => guardSupabase(() async {
    // Never replace an existing session with a new guest.
    if (_auth.currentSession != null) return;
    await _auth.signInAnonymously();
  });

  @override
  Future<void> sendSignUpCode(String email) => guardSupabase(
    // Not signUp(): that would create a second user and lose the progress.
    () => _auth.updateUser(UserAttributes(email: email)),
  );

  @override
  Future<void> verifySignUpCode({
    required String email,
    required String code,
  }) => guardSupabase(
    () => _auth.verifyOTP(email: email, token: code, type: OtpType.emailChange),
  );

  @override
  Future<void> sendResetCode(String email) =>
      guardSupabase(() => _auth.resetPasswordForEmail(email));

  @override
  Future<void> verifyResetCode({
    required String email,
    required String code,
  }) async {
    _resettingPassword = true;
    try {
      await guardSupabase(
        () =>
            _auth.verifyOTP(email: email, token: code, type: OtpType.recovery),
      );
    } on AppFailure {
      _resettingPassword = false;
      rethrow;
    }
  }

  @override
  Future<void> setPassword(String password) async {
    const marker = {_passwordSet: true};
    await guardSupabase(() async {
      try {
        await _auth.updateUser(
          UserAttributes(password: password, data: marker),
        );
      } on AuthException catch (error) {
        // The password is already this one, for example after a retry.
        if (error.code != 'same_password') rethrow;
        await _auth.updateUser(UserAttributes(data: marker));
      }
    });
    _resettingPassword = false;
    _changes.add(currentStatus);
  }

  @override
  Future<void> logIn({required String email, required String password}) =>
      guardSupabase(
        () => _auth.signInWithPassword(email: email, password: password),
      );

  @override
  Future<void> logOut() async {
    try {
      await guardSupabase(() => _auth.signOut());
    } on OfflineFailure {
      // The session is already removed from this device.
    }
    await _google.forget();
  }

  @override
  bool get hasGoogle => _google.isAvailable;

  @override
  Future<void> continueWithGoogle({bool leaveGuest = false}) async {
    final token = leaveGuest && _takenAccount != null
        ? _takenAccount
        : await _google.choose();
    _takenAccount = null;
    if (token == null) return;
    if (leaveGuest || _auth.currentUser?.isAnonymous != true) {
      return _logInWithGoogle(token);
    }
    await guardSupabase(() async {
      try {
        // Not signInWithIdToken(): that would create a second user and lose
        // the progress.
        await _auth.linkIdentityWithIdToken(
          provider: OAuthProvider.google,
          idToken: token.idToken,
          nonce: token.nonce,
        );
      } on AuthException catch (error) {
        const taken = {'identity_already_exists', 'email_exists'};
        if (!taken.contains(error.code)) rethrow;
        _takenAccount = token;
        throw const ValidationFailure(ValidationReason.googleAccountTaken);
      }
    });
  }

  Future<void> _logInWithGoogle(GoogleToken token) => guardSupabase(
    () => _auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: token.idToken,
      nonce: token.nonce,
    ),
  );

  @override
  Future<bool> deleteAccount({String? password}) async {
    if (!await _isAlreadyDeleted()) {
      // The server only deletes an account that logged in just now.
      if (currentStatus case Registered(:final email)) {
        if (password != null) {
          await logIn(email: email, password: password);
        } else if (!await _confirmWithGoogle()) {
          return false;
        }
      }
      await guardSupabase(
        () => Supabase.instance.client.rpc<void>('delete_my_account'),
      );
    }
    try {
      await guardSupabase(() => _auth.signOut());
    } on AppFailure {
      // The user is gone and the session is already removed from this device.
    }
    await _google.forget(revoke: true);
    return true;
  }

  /// True when an earlier try worked but its answer never arrived.
  Future<bool> _isAlreadyDeleted() => guardSupabase(() async {
    try {
      await _auth.getUser();
      return false;
    } on AuthException catch (error) {
      if (error.code == 'user_not_found') return true;
      rethrow;
    }
  });

  Future<bool> _confirmWithGoogle() async {
    final token = await _google.choose();
    if (token == null) return false;
    // Logging in with another Google account would switch to that user, and
    // the wrong account would be deleted.
    final own = await guardSupabase(_auth.getUserIdentities);
    final isOwn = own.any(
      (identity) =>
          identity.provider == 'google' &&
          identity.identityData?['sub'] == token.subject,
    );
    if (!isOwn) {
      throw const ValidationFailure(ValidationReason.googleAccountWrong);
    }
    await _logInWithGoogle(token);
    return true;
  }

  void dispose() {
    unawaited(_subscription?.cancel());
    unawaited(_changes.close());
  }
}

/// Saved in the user's metadata once a password exists. Users can edit their
/// own metadata, so it only guides the screens and grants no rights.
const _passwordSet = 'password_set';

@visibleForTesting
AuthStatus statusForUser(
  User? user, {
  required bool resettingPassword,
  required bool expired,
}) {
  if (user == null) return NoSession(expired: expired);
  if (user.isAnonymous) return Guest(user.id);
  if (resettingPassword) return PasswordPending(user.id, isReset: true);
  final hasPassword = user.userMetadata?[_passwordSet] == true;
  final providers = user.appMetadata['providers'];
  final hasGoogle = providers is List && providers.contains('google');
  if (!hasPassword && !hasGoogle) {
    return PasswordPending(user.id, isReset: false);
  }
  return Registered(user.id, email: user.email ?? '', hasPassword: hasPassword);
}
