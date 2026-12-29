import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';
import '../../../core/widgets/account_badge.dart';
import '../domain/review.dart';

final reviewRepositoryProvider = Provider<ReviewRepository>(
  (ref) => SupabaseReviewRepository(),
);

/// Every method throws an `AppFailure` when it fails.
abstract interface class ReviewRepository {
  Future<CourseReviews> fetchReviews(String courseId);

  /// Adds or replaces the user's review. Fails with
  /// [ValidationReason.reviewInvalid] for links or email addresses, and with a
  /// `PermissionFailure` when the user may not review this course.
  Future<void> save(
    String courseId, {
    required int stars,
    required String body,
  });
  Future<void> deleteMine(String courseId);
  Future<void> report(String courseId, String authorId);
}

class SupabaseReviewRepository implements ReviewRepository {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<CourseReviews> fetchReviews(String courseId) =>
      guardSupabase(() async {
        final (rows, rating) = await (
          _client
              .from('course_reviews')
              .select(
                'user_id, stars, body, author_badge, '
                'reviewer:profiles(nickname)',
              )
              .eq('course_id', courseId)
              .order('updated_at', ascending: false)
              .limit(CourseReviews.shown),
          _client.rpc<List<dynamic>>(
            'get_course_rating',
            params: {'p_course_id': courseId},
          ),
        ).wait;
        final summary = rating.cast<Map<String, dynamic>>().firstOrNull;
        return CourseReviews(
          average: (summary?['average'] as num?)?.toDouble(),
          count: summary?['review_count'] as int? ?? 0,
          reviews: [
            for (final row in rows)
              CourseReview(
                authorId: row['user_id'] as String,
                nickname:
                    (row['reviewer'] as Map<String, dynamic>?)?['nickname']
                        as String? ??
                    '',
                badge: AccountBadge.fromCode(row['author_badge']),
                stars: row['stars'] as int,
                body: row['body'] as String,
              ),
          ],
        );
      });

  @override
  Future<void> save(
    String courseId, {
    required int stars,
    required String body,
  }) => guardSupabase(() async {
    try {
      await _client.rpc<void>(
        'save_review',
        params: {
          'p_course_id': courseId,
          'p_stars': stars,
          'p_body': body.trim(),
        },
      );
    } on PostgrestException catch (error) {
      if (error.code == '22023') {
        throw const ValidationFailure(ValidationReason.reviewInvalid);
      }
      rethrow;
    }
  });

  @override
  Future<void> deleteMine(String courseId) => guardSupabase(
    () => _client.rpc<void>(
      'delete_my_review',
      params: {'p_course_id': courseId},
    ),
  );

  @override
  Future<void> report(String courseId, String authorId) => guardSupabase(
    () => _client.rpc<void>(
      'report_review',
      params: {'p_course_id': courseId, 'p_user_id': authorId},
    ),
  );
}
