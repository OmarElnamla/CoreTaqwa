import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/domain/auth_status.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../courses/data/course_repository.dart';
import '../../courses/domain/course.dart';
import '../data/profile_repository.dart';
import '../domain/profile.dart';

/// The user's own account. Null for guests.
final ownProfileProvider = FutureProvider.autoDispose<OwnProfile?>((ref) async {
  final status = ref.watch(authControllerProvider);
  if (status is! Registered) return null;
  return ref.watch(profileRepositoryProvider).fetchOwnProfile(status.userId);
});

/// The page of a person, by user ID. Null when there is none.
final publicProfileProvider = FutureProvider.autoDispose
    .family<PublicProfile?, String>((ref, userId) async {
      if (ref.watch(currentUserIdProvider) == null) return null;
      return ref.watch(profileRepositoryProvider).fetchProfile(userId);
    });

/// The open courses of a person, by nickname.
final personCoursesProvider = FutureProvider.autoDispose
    .family<List<CourseSummary>, String>((ref, nickname) async {
      if (ref.watch(currentUserIdProvider) == null) return const [];
      return ref.watch(courseRepositoryProvider).fetchCoursesOf(nickname);
    });
