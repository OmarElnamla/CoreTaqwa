import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../data/review_repository.dart';
import '../domain/review.dart';

/// The reviews of a course, by course ID.
final courseReviewsProvider = FutureProvider.autoDispose
    .family<CourseReviews, String>((ref, courseId) {
      ref.watch(currentUserIdProvider);
      return ref.watch(reviewRepositoryProvider).fetchReviews(courseId);
    });
