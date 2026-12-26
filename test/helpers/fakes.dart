import 'dart:async';

import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/settings_store.dart';
import 'package:coretaqwa/features/auth/data/auth_repository.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/profile/data/profile_repository.dart';

class FakeSettingsStore implements SettingsStore {
  FakeSettingsStore([Map<SettingKey, String>? values]) : values = {...?values};

  final Map<SettingKey, String> values;

  @override
  String? read(SettingKey key) => values[key];

  @override
  Future<void> write(SettingKey key, String value) async => values[key] = value;
}

/// Behaves like the server: accepts [validCode] and one existing account.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository([this._status = const NoSession()]);

  static const validCode = '123456';
  static const existingEmail = 'member@example.com';
  static const existingPassword = 'Passw0rdOne';

  AuthStatus _status;
  AppFailure? nextFailure;
  final calls = <String>[];
  final _changes = StreamController<AuthStatus>.broadcast();
  String _pendingEmail = '';

  void emit(AuthStatus status) {
    _status = status;
    _changes.add(status);
  }

  void _call(String name) {
    calls.add(name);
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
  }

  @override
  AuthStatus get currentStatus => _status;

  @override
  Stream<AuthStatus> get statusChanges => _changes.stream;

  @override
  Future<void> initialize() async => _call('initialize');

  @override
  Future<void> startGuest() async {
    _call('startGuest');
    emit(const Guest('guest-id'));
  }

  @override
  Future<void> sendSignUpCode(String email) async {
    _call('sendSignUpCode');
    if (email == existingEmail) {
      throw const ValidationFailure(ValidationReason.emailTaken);
    }
    _pendingEmail = email;
  }

  @override
  Future<void> verifySignUpCode({
    required String email,
    required String code,
  }) async {
    _call('verifySignUpCode');
    _checkCode(code);
    emit(PasswordPending(_status.userId!, isReset: false));
  }

  @override
  Future<void> sendResetCode(String email) async {
    _call('sendResetCode');
    _pendingEmail = email;
  }

  @override
  Future<void> verifyResetCode({
    required String email,
    required String code,
  }) async {
    _call('verifyResetCode');
    _checkCode(code);
    emit(const PasswordPending('member-id', isReset: true));
  }

  @override
  Future<void> setPassword(String password) async {
    _call('setPassword');
    emit(Registered(_status.userId!, email: _pendingEmail));
  }

  @override
  Future<void> logIn({required String email, required String password}) async {
    _call('logIn');
    if (email != existingEmail || password != existingPassword) {
      throw const ValidationFailure(ValidationReason.wrongCredentials);
    }
    emit(Registered('member-id', email: email));
  }

  @override
  Future<void> logOut() async {
    _call('logOut');
    emit(const NoSession());
  }

  void _checkCode(String code) {
    if (code != validCode) {
      throw const ValidationFailure(ValidationReason.invalidCode);
    }
  }
}

class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository([Map<String, String>? nicknames])
    : nicknames = {...?nicknames};

  final Map<String, String> nicknames;
  AppFailure? nextFailure;

  @override
  Future<String?> fetchNickname(String userId) async {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
    return nicknames[userId];
  }

  @override
  Future<void> saveNickname(String userId, String nickname) async {
    final taken = nicknames.entries.any(
      (entry) => entry.key != userId && entry.value == nickname,
    );
    if (taken) throw const ValidationFailure(ValidationReason.nicknameTaken);
    nicknames[userId] = nickname;
  }
}
