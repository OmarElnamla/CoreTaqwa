/// Everything that can go wrong, in terms the app understands.
///
/// Repositories throw these. Nothing above them sees a Supabase exception.
/// `sealed` makes the compiler check that every case is handled.
sealed class AppFailure implements Exception {
  const AppFailure();
}

class OfflineFailure extends AppFailure {
  const OfflineFailure();
}

class RateLimitedFailure extends AppFailure {
  const RateLimitedFailure();
}

class SessionExpiredFailure extends AppFailure {
  const SessionExpiredFailure();
}

class PermissionFailure extends AppFailure {
  const PermissionFailure();
}

/// The server refused what the user typed.
class ValidationFailure extends AppFailure {
  const ValidationFailure(this.reason);

  final ValidationReason reason;
}

class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure();
}

enum ValidationReason {
  invalidEmail,
  emailTaken,
  invalidCode,
  wrongCredentials,
  weakPassword,
  nicknameTaken,
  nicknameReserved,
  nicknameInvalid,
  alreadyReported,

  /// The course was resubmitted, or another admin decided first.
  courseChanged,

  /// The creator changed the quiz while the learner had it open.
  quizChanged,

  /// More quiz attempts than the server allows in an hour.
  tooManyAttempts,
}
