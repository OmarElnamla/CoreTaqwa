import '../../../core/widgets/account_badge.dart';

/// One person's review of a course.
class CourseReview {
  const CourseReview({
    required this.authorId,
    required this.nickname,
    required this.stars,
    required this.body,
    this.badge,
  });

  static const maxBody = 300;

  final String authorId;
  final String nickname;
  final AccountBadge? badge;

  /// 1 to 5.
  final int stars;

  /// Empty when the author wrote no text.
  final String body;
}

/// The reviews of a course on its page.
class CourseReviews {
  const CourseReviews({required this.reviews, this.average, this.count = 0});

  /// The newest first, at most [shown].
  final List<CourseReview> reviews;

  /// Null until at least 3 people rated the course.
  final double? average;
  final int count;

  static const shown = 20;
}
