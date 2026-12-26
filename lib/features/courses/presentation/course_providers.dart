import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/course_repository.dart';
import '../domain/course.dart';

/// Watching this reloads the data when another user logs in.
final _userIdProvider = Provider<String?>(
  (ref) => ref.watch(authControllerProvider.select((status) => status.userId)),
);

/// One course, or null when it is no longer available.
final courseProvider = FutureProvider.autoDispose.family<Course?, String>((
  ref,
  id,
) async {
  if (ref.watch(_userIdProvider) == null) return null;
  return ref.watch(courseRepositoryProvider).fetchCourse(id);
});

/// The courses in My Learning.
final startedCoursesProvider = FutureProvider.autoDispose<List<StartedCourse>>((
  ref,
) async {
  if (ref.watch(_userIdProvider) == null) return const [];
  return ref.watch(courseRepositoryProvider).fetchStarted();
});

final publishedCoursesProvider =
    AsyncNotifierProvider.autoDispose<PublishedCourses, CourseList>(
      PublishedCourses.new,
    );

/// The part of the course list loaded so far.
class CourseList {
  const CourseList({
    this.items = const [],
    this.hasMore = false,
    this.moreFailure,
  });

  final List<CourseSummary> items;
  final bool hasMore;

  /// Why the next page could not be loaded, if it failed.
  final AppFailure? moreFailure;
}

/// Loads the Home list page by page.
class PublishedCourses extends AsyncNotifier<CourseList> {
  static const pageSize = 20;

  // Rows read so far. Differs from the list length when a row came twice.
  var _offset = 0;
  var _loadingMore = false;

  @override
  Future<CourseList> build() async {
    _offset = 0;
    _loadingMore = false;
    if (ref.watch(_userIdProvider) == null) return const CourseList();
    final page = await _fetch();
    _offset = page.length;
    return CourseList(items: page, hasMore: page.length == pageSize);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (_loadingMore || current == null || !current.hasMore) return;
    _loadingMore = true;
    if (current.moreFailure != null) {
      state = AsyncData(CourseList(items: current.items, hasMore: true));
    }
    try {
      final page = await _fetch();
      // A refresh may have replaced the list while this page was loading.
      if (!ref.mounted || !_loadingMore) return;
      _offset += page.length;
      // A course published in between pushes rows down, so one can repeat.
      final known = {for (final course in current.items) course.id};
      state = AsyncData(
        CourseList(
          items: [
            ...current.items,
            ...page.where((course) => !known.contains(course.id)),
          ],
          hasMore: page.length == pageSize,
        ),
      );
    } on AppFailure catch (failure) {
      if (!ref.mounted || !_loadingMore) return;
      state = AsyncData(
        CourseList(items: current.items, hasMore: true, moreFailure: failure),
      );
    } finally {
      _loadingMore = false;
    }
  }

  Future<List<CourseSummary>> _fetch() => ref
      .read(courseRepositoryProvider)
      .fetchPublished(offset: _offset, limit: pageSize);
}
