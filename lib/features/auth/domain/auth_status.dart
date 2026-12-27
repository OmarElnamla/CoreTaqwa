/// Who is using the app right now. The router reacts to every change.
sealed class AuthStatus {
  const AuthStatus();

  String? get userId => null;

  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType &&
      other is AuthStatus &&
      other.userId == userId;

  @override
  int get hashCode => Object.hash(runtimeType, userId);
}

/// The saved session is still being read.
class Restoring extends AuthStatus {
  const Restoring();
}

/// First launch, logged out, or the server ended the session.
class NoSession extends AuthStatus {
  const NoSession({this.expired = false});

  /// True when the server ended the session, so the app can explain it.
  final bool expired;
}

class Guest extends AuthStatus {
  const Guest(this.userId);

  @override
  final String userId;
}

/// The email is verified but a password must still be chosen.
class PasswordPending extends AuthStatus {
  const PasswordPending(this.userId, {required this.isReset});

  @override
  final String userId;

  /// True after "Forgot password", false for a new account.
  final bool isReset;
}

class Registered extends AuthStatus {
  const Registered(this.userId, {required this.email, this.hasPassword = true});

  @override
  final String userId;

  /// The user's own email. Never shown to anyone else.
  final String email;

  /// False for someone who only uses Google.
  final bool hasPassword;
}
