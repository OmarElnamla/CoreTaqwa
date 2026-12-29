import '../../l10n/generated/app_localizations.dart';
import 'app_failure.dart';

/// The friendly, translated text for a failure.
String failureMessage(AppFailure failure, AppLocalizations l10n) =>
    switch (failure) {
      OfflineFailure() => l10n.errorOffline,
      RateLimitedFailure() => l10n.errorRateLimited,
      SessionExpiredFailure() => l10n.errorSessionExpired,
      PermissionFailure() => l10n.errorPermission,
      UnexpectedFailure() => l10n.errorUnexpected,
      ValidationFailure(:final reason) => switch (reason) {
        ValidationReason.invalidEmail => l10n.authInvalidEmail,
        ValidationReason.emailTaken => l10n.authEmailTaken,
        ValidationReason.invalidCode => l10n.authInvalidCode,
        ValidationReason.wrongCredentials => l10n.authWrongCredentials,
        ValidationReason.googleAccountTaken => l10n.authGoogleTaken,
        ValidationReason.googleFailed => l10n.authGoogleFailed,
        ValidationReason.googleAccountWrong => l10n.authGoogleWrong,
        ValidationReason.weakPassword => l10n.authWeakPassword,
        ValidationReason.nicknameTaken => l10n.nicknameTaken,
        ValidationReason.nicknameReserved => l10n.nicknameReserved,
        ValidationReason.nicknameInvalid => l10n.nicknameInvalid,
        ValidationReason.pictureInvalid => l10n.pictureInvalid,
        ValidationReason.certificateName => l10n.certificateNameInvalid,
        ValidationReason.alreadyReported => l10n.reportAlready,
        ValidationReason.courseChanged => l10n.reviewChanged,
        ValidationReason.closingPassed => l10n.reviewClosingPassed,
        ValidationReason.applicationChanged => l10n.applicationChanged,
        ValidationReason.courseUnavailable => l10n.courseUnavailable,
        ValidationReason.attemptWaiting => l10n.quizWaitingTitle,
        ValidationReason.quizChanged => l10n.quizChanged,
        ValidationReason.planNoVideos => l10n.planNoVideos,
        ValidationReason.planTooMany => l10n.planTooMany,
        ValidationReason.planLimit => l10n.planLimit,
        ValidationReason.quizWriterLimit => l10n.quizWriterLimit,
        ValidationReason.planUnavailable => l10n.planUnavailable,
        ValidationReason.helpLimit => l10n.helpLimit,
        ValidationReason.helpUnavailable => l10n.helpUnavailable,
        ValidationReason.tooManyAttempts => l10n.quizTooMany,
        ValidationReason.reviewInvalid => l10n.reviewInvalid,
      },
    };
