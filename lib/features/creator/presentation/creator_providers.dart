import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/widgets/paged_list.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../courses/presentation/course_providers.dart';
import '../data/course_plan_repository.dart';
import '../data/creator_repository.dart';
import '../domain/course_plan.dart';
import '../domain/creator_application.dart';
import '../domain/managed_course.dart';

/// The user's own application to make courses. Null when there is none.
final myApplicationProvider = FutureProvider.autoDispose<CreatorApplication?>((
  ref,
) async {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return null;
  return ref.watch(creatorRepositoryProvider).fetchApplication(userId);
});

final ownCoursesProvider =
    AsyncNotifierProvider.autoDispose<OwnCourses, PagedList<OwnCourse>>(
      OwnCourses.new,
    );

/// The list in the Create tab.
class OwnCourses extends PagedNotifier<OwnCourse> {
  @override
  bool watchDependencies() => ref.watch(currentUserIdProvider) != null;

  @override
  Future<List<OwnCourse>> fetchPage({
    required int offset,
    required int limit,
  }) => ref
      .read(creatorRepositoryProvider)
      .fetchOwn(ref.read(currentUserIdProvider)!, offset: offset, limit: limit);

  @override
  String idOf(OwnCourse item) => item.id;

  /// Returns the ID of the new course.
  Future<String> create(CourseDetails details) async {
    final id = await ref.read(creatorRepositoryProvider).createCourse(details);
    if (ref.mounted) ref.invalidateSelf();
    return id;
  }

  /// Returns the ID of the new course.
  Future<String> copy(String courseId) async {
    final id = await ref.read(creatorRepositoryProvider).copyCourse(courseId);
    if (ref.mounted) ref.invalidateSelf();
    return id;
  }

  /// Saves what the AI helper suggested. Returns the ID of the new course.
  Future<String> createPlanned(CoursePlan plan) async {
    final id = await ref.read(coursePlanRepositoryProvider).save(plan);
    if (ref.mounted) ref.invalidateSelf();
    return id;
  }
}

/// The numbers of a course, by course ID.
final courseStatsProvider = FutureProvider.autoDispose
    .family<CourseStats, String>(
      (ref, courseId) =>
          ref.watch(creatorRepositoryProvider).fetchStats(courseId),
    );

/// What learners get wrong most, by course ID.
final hardQuestionsProvider = FutureProvider.autoDispose
    .family<List<HardQuestion>, String>(
      (ref, courseId) =>
          ref.watch(creatorRepositoryProvider).fetchHardQuestions(courseId),
    );

/// The learners of a course, by course ID.
final courseLearnersProvider = AsyncNotifierProvider.autoDispose
    .family<CourseLearners, PagedList<CourseLearner>, String>(
      CourseLearners.new,
    );

class CourseLearners extends PagedNotifier<CourseLearner> {
  CourseLearners(this.courseId);

  final String courseId;

  @override
  bool watchDependencies() => ref.watch(currentUserIdProvider) != null;

  @override
  Future<List<CourseLearner>> fetchPage({
    required int offset,
    required int limit,
  }) => ref
      .read(creatorRepositoryProvider)
      .fetchLearners(courseId, offset: offset, limit: limit);

  @override
  String idOf(CourseLearner item) => item.nickname;
}

final attemptsToMarkProvider =
    AsyncNotifierProvider.autoDispose<AttemptsToMark, PagedList<AttemptToMark>>(
      AttemptsToMark.new,
    );

/// Typed answers that wait for the user.
class AttemptsToMark extends PagedNotifier<AttemptToMark> {
  @override
  bool watchDependencies() => ref.watch(currentUserIdProvider) != null;

  @override
  Future<List<AttemptToMark>> fetchPage({
    required int offset,
    required int limit,
  }) => ref
      .read(creatorRepositoryProvider)
      .fetchToMark(offset: offset, limit: limit);

  @override
  String idOf(AttemptToMark item) => item.id;

  Future<void> mark(AttemptToMark attempt, Map<int, bool> marks) async {
    await ref.read(creatorRepositoryProvider).mark(attempt.id, marks);
    if (ref.mounted) ref.invalidateSelf();
  }
}

/// One course for its creator or an admin. Null when it is not available.
final managedCourseProvider = AsyncNotifierProvider.autoDispose
    .family<ManagedCourseController, ManagedCourse?, String>(
      ManagedCourseController.new,
    );

/// Loads a course for editing and runs every change to it.
class ManagedCourseController extends AsyncNotifier<ManagedCourse?> {
  ManagedCourseController(this.courseId);

  final String courseId;

  CreatorRepository get _repository => ref.read(creatorRepositoryProvider);

  @override
  Future<ManagedCourse?> build() async {
    if (ref.watch(currentUserIdProvider) == null) return null;
    return ref.watch(creatorRepositoryProvider).fetchCourse(courseId);
  }

  /// Runs [change], then loads the course again to show what was saved.
  Future<void> run(
    Future<void> Function(CreatorRepository repository) change,
  ) async {
    // Leaving the screen must not interrupt the reload.
    final link = ref.keepAlive();
    try {
      await change(_repository);
      if (!ref.mounted) return;
      ref.invalidate(ownCoursesProvider);
      try {
        final course = await _repository.fetchCourse(courseId);
        if (ref.mounted) state = AsyncData(course);
      } on AppFailure catch (failure, stackTrace) {
        // The change itself was saved. Reporting this as a failed save would
        // make the user save again, and add the same lesson twice.
        if (ref.mounted) state = AsyncError(failure, stackTrace);
      }
    } finally {
      link.close();
    }
  }

  /// Returns what is missing. Empty means the course was submitted.
  Future<List<CourseProblem>> submit() async {
    var problems = const <CourseProblem>[];
    await run(
      (repository) async => problems = await repository.submit(courseId),
    );
    // The course of a trusted account is on Home at once.
    if (ref.mounted) ref.invalidate(publishedCoursesProvider);
    return problems;
  }

  Future<void> returnToDraft() async {
    await run((repository) => repository.returnToDraft(courseId));
    // A published course has just left Home.
    if (ref.mounted) ref.invalidate(publishedCoursesProvider);
  }

  /// For some [days] or until [closesAt]. Without both there is no time limit.
  Future<void> openAgain({int? days, DateTime? closesAt}) async {
    await run(
      (repository) =>
          repository.openAgain(courseId, days: days, closesAt: closesAt),
    );
    if (ref.mounted) ref.invalidate(publishedCoursesProvider);
  }

  Future<void> delete() async {
    await _repository.deleteCourse(courseId);
    if (ref.mounted) ref.invalidate(ownCoursesProvider);
  }
}
