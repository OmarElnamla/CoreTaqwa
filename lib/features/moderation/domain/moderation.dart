import '../../creator/domain/creator_application.dart';

/// Why a learner reports a course.
enum ReportReason {
  inappropriate,
  copyright,
  misleading,
  spam,

  /// About the person, such as an insulting nickname, not about the course.
  creator,
  other,

  /// About a suggestion of the AI helper, not about a course.
  ai,

  /// About one learner's review of a course.
  review;

  /// What a learner can choose for a course.
  static const forCourses = [
    inappropriate,
    copyright,
    misleading,
    spam,
    creator,
    other,
  ];

  static const maxDetails = 1000;

  /// The database uses the same names.
  factory ReportReason.fromCode(String code) => values.byName(code);
}

/// An open report, as an admin sees it. It does not say who sent it.
class Report {
  const Report({
    required this.id,
    required this.courseId,
    required this.courseTitle,
    required this.isArabic,
    required this.reason,
    required this.details,
    this.reviewUserId,
  });

  final String id;

  /// Who wrote the review, for a report about a review.
  final String? reviewUserId;

  /// Null for a report about the AI helper.
  final String? courseId;
  final String? courseTitle;
  final bool isArabic;
  final ReportReason reason;
  final String details;
}

/// A course that waits for an admin.
class PendingCourse {
  const PendingCourse({
    required this.id,
    required this.title,
    required this.isArabic,
    required this.creatorNickname,
  });

  final String id;
  final String title;
  final bool isArabic;
  final String creatorNickname;
}

/// An application to make courses that waits for an admin.
class PendingApplication {
  const PendingApplication({required this.nickname, required this.application});

  final String nickname;
  final CreatorApplication application;
}

class BlockedCreator {
  const BlockedCreator({required this.id, required this.nickname});

  final String id;
  final String nickname;
}

/// The longest reason an admin can give a creator.
const maxDecisionReason = 1000;
