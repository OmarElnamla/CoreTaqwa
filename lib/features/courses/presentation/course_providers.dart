import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/paged_list.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/course_repository.dart';
import '../domain/course.dart';

/// One course, or null when it is no longer available.
final courseProvider = FutureProvider.autoDispose.family<Course?, String>((
  ref,
  id,
) async {
  if (ref.watch(currentUserIdProvider) == null) return null;
  return ref.watch(courseRepositoryProvider).fetchCourse(id);
});

/// The courses in My Learning.
final startedCoursesProvider = FutureProvider.autoDispose<List<StartedCourse>>((
  ref,
) async {
  if (ref.watch(currentUserIdProvider) == null) return const [];
  return ref.watch(courseRepositoryProvider).fetchStarted();
});

final publishedCoursesProvider =
    AsyncNotifierProvider.autoDispose<
      PublishedCourses,
      PagedList<CourseSummary>
    >(PublishedCourses.new);

/// The Home list.
class PublishedCourses extends PagedNotifier<CourseSummary> {
  @override
  bool watchDependencies() => ref.watch(currentUserIdProvider) != null;

  @override
  Future<List<CourseSummary>> fetchPage({
    required int offset,
    required int limit,
  }) => ref
      .read(courseRepositoryProvider)
      .fetchPublished(offset: offset, limit: limit);

  @override
  String idOf(CourseSummary item) => item.id;
}
