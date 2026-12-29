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

  /// The Google account, or its email, belongs to another user here.
  googleAccountTaken,

  /// Google gave no answer the app can use.
  googleFailed,

  /// Not the Google account of the logged-in user.
  googleAccountWrong,
  weakPassword,
  nicknameTaken,
  nicknameReserved,
  nicknameInvalid,

  /// The file is not a picture the app can read.
  pictureInvalid,

  /// Too short, too long, or more than one line.
  certificateName,
  alreadyReported,

  /// The course was resubmitted, or another admin decided first.
  courseChanged,

  /// The creator chose a closing time that is over.
  closingPassed,

  /// The applicant or another admin was faster.
  applicationChanged,

  /// The course closed or was taken back while the learner had it open.
  courseUnavailable,

  /// The creator changed the quiz while the learner had it open.
  quizChanged,

  /// The creator still has to mark an earlier attempt.
  attemptWaiting,

  /// The creator allows one attempt at this quiz, and it was used.
  attemptUsed,

  /// The app cannot use the chosen file.
  fileInvalid,

  /// Larger than the server takes.
  fileTooLarge,

  /// The server took no more files of this creator, or the course is locked.
  fileRefused,

  /// Not a PDF, or a file on Google Drive that is not public.
  bookUnreadable,

  /// The AI helper found no public video that the app can play.
  planNoVideos,

  /// More videos than the AI helper takes at once.
  planTooMany,

  /// More uses of the AI helper than the server allows in a day.
  planLimit,

  /// More drafted quizzes than the server allows in a day.
  quizWriterLimit,

  /// The AI helper has a problem of its own, or is not set up.
  planUnavailable,

  /// More questions to the help assistant than the server allows in a day.
  helpLimit,

  /// The help assistant is busy, has a problem of its own, or is not set up.
  helpUnavailable,

  /// More quiz attempts than the server allows in an hour.
  tooManyAttempts,

  /// A review with a link or an email address, or too long.
  reviewInvalid,

  /// More messages about the app than the server takes in a day.
  feedbackLimit,

  /// No account has the nickname that an admin typed.
  accountNotFound,
}
