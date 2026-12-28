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

final courseFilterProvider =
    NotifierProvider<CourseFilterController, CourseFilter>(
      CourseFilterController.new,
    );

/// What the user searches for. It starts empty for another user.
class CourseFilterController extends Notifier<CourseFilter> {
  @override
  CourseFilter build() {
    ref.watch(currentUserIdProvider);
    return (query: '', isArabic: null, length: null);
  }

  void search(String query) => state = (
    query: query.trim(),
    isArabic: state.isArabic,
    length: state.length,
  );

  void showLanguage({required bool? isArabic}) =>
      state = (query: state.query, isArabic: isArabic, length: state.length);

  void showLength(CourseLength? length) =>
      state = (query: state.query, isArabic: state.isArabic, length: length);
}

/// The Home list.
class PublishedCourses extends PagedNotifier<CourseSummary> {
  late CourseFilter _filter;

  @override
  bool watchDependencies() {
    _filter = ref.watch(courseFilterProvider);
    return ref.watch(currentUserIdProvider) != null;
  }

  @override
  Future<List<CourseSummary>> fetchPage({
    required int offset,
    required int limit,
  }) => ref
      .read(courseRepositoryProvider)
      .fetchPublished(_filter, offset: offset, limit: limit);

  @override
  String idOf(CourseSummary item) => item.id;
}
