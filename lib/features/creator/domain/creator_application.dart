/// Matches the names in the database.
enum ApplicationStatus { pending, approved, rejected }

/// What someone tells the admins before they may make courses. It holds a real
/// name, so only the applicant and admins ever see it.
class ApplicationAnswers {
  const ApplicationAnswers({
    required this.fullName,
    required this.subject,
    required this.motivation,
    this.link,
  });

  static const minName = 3;
  static const maxName = 100;
  static const minSubject = 10;
  static const maxSubject = 500;
  static const minMotivation = 10;
  static const maxMotivation = 1000;
  static const maxLink = 300;

  final String fullName;
  final String subject;
  final String motivation;
  final String? link;
}

class CreatorApplication {
  const CreatorApplication({
    required this.userId,
    required this.answers,
    required this.status,
    required this.rejectionReason,
    required this.submittedAt,
  });

  /// Reads a row of `creator_applications`.
  factory CreatorApplication.fromRow(Map<String, dynamic> row) =>
      CreatorApplication(
        userId: row['user_id'] as String,
        answers: ApplicationAnswers(
          fullName: row['full_name'] as String,
          subject: row['subject'] as String,
          motivation: row['motivation'] as String,
          link: row['link'] as String?,
        ),
        status: ApplicationStatus.values.byName(row['status'] as String),
        rejectionReason: row['rejection_reason'] as String?,
        submittedAt: row['submitted_at'] as String,
      );

  final String userId;
  final ApplicationAnswers answers;
  final ApplicationStatus status;
  final String? rejectionReason;

  /// Exactly as the server sent it, because a decision must name this moment.
  final String submittedAt;
}

/// Completes a web address, or returns null when [text] is not one.
///
/// People often leave out `https://`, which the database asks for.
String? webAddress(String text) {
  final link = text.trim();
  if (link.contains(RegExp(r'\s'))) return null;
  final uri = Uri.tryParse(link.contains('://') ? link : 'https://$link');
  final isValid =
      uri != null &&
      (uri.isScheme('https') || uri.isScheme('http')) &&
      uri.userInfo.isEmpty &&
      RegExp(r'^[^.]+(\.[^.]+)+$').hasMatch(uri.host) &&
      '$uri'.length <= ApplicationAnswers.maxLink;
  return isValid ? '$uri' : null;
}
