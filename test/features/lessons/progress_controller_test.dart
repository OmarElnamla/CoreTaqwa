import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/features/auth/data/auth_repository.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/auth/presentation/auth_controller.dart';
import 'package:coretaqwa/features/courses/data/course_repository.dart';
import 'package:coretaqwa/features/courses/domain/course.dart';
import 'package:coretaqwa/features/lessons/data/progress_repository.dart';
import 'package:coretaqwa/features/lessons/domain/watch_tracker.dart';
import 'package:coretaqwa/features/lessons/presentation/progress_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';

// testWidgets is used for its fake clock, so waiting 10 seconds is instant.
void main() {
  late FakeAuthRepository auth;
  late FakeProgressRepository progress;
  late ProviderContainer container;

  Future<void> start(WidgetTester tester) async {
    auth = FakeAuthRepository(const Guest('guest-id'));
    progress = FakeProgressRepository();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        progressRepositoryProvider.overrideWithValue(progress),
        courseRepositoryProvider.overrideWithValue(
          FakeCourseRepository(progress),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(progressControllerProvider, (_, _) {});
    await container.read(authControllerProvider.notifier).restore();
    await tester.pump();
  }

  void add(List<PlayedRange> ranges) => container
      .read(progressControllerProvider.notifier)
      .add('lesson', ranges: ranges, durationSeconds: 100);
  ProgressState state() => container.read(progressControllerProvider);

  testWidgets('saves and publishes the server total', (tester) async {
    await start(tester);
    add([(start: 0, end: 30)]);
    await tester.pump();
    expect(state().saved['lesson']!.watchedSeconds, 30);
    expect(state().unsaved, isEmpty);
    await tester.pump(ProgressController.retryDelay);
    expect(progress.calls, hasLength(1));
  });

  testWidgets('progress added during a save goes out right after it', (
    tester,
  ) async {
    await start(tester);
    add([(start: 0, end: 30)]);
    add([(start: 30, end: 40)]);
    await tester.pump();
    expect(progress.calls, hasLength(2));
    expect(state().saved['lesson']!.watchedSeconds, 40);
  });

  testWidgets('keeps progress while offline and sends it later', (
    tester,
  ) async {
    await start(tester);
    progress.failures.addAll([const OfflineFailure(), const OfflineFailure()]);
    add([(start: 0, end: 30)]);
    await tester.pump();
    expect(state().unsaved, {'lesson'});

    add([(start: 30, end: 40)]);
    await tester.pump();
    expect(state().unsaved, {'lesson'});

    await tester.pump(ProgressController.retryDelay);
    expect(progress.calls.last, [(start: 0, end: 40)]);
    expect(state().saved['lesson']!.watchedSeconds, 40);
    expect(state().unsaved, isEmpty);
  });

  testWidgets('sends seconds again when the server says "too fast"', (
    tester,
  ) async {
    await start(tester);
    progress.acceptNext = false;
    add([(start: 0, end: 30)]);
    await tester.pump();
    expect(state().saved['lesson']!.watchedSeconds, 0);

    await tester.pump(ProgressController.retryDelay);
    expect(state().saved['lesson']!.watchedSeconds, 30);
  });

  testWidgets('stops when the course is no longer available', (tester) async {
    await start(tester);
    progress.failures.add(const PermissionFailure());
    add([(start: 0, end: 30)]);
    await tester.pump();
    await tester.pump(ProgressController.retryDelay * 3);
    expect(progress.calls, hasLength(1));
    expect(state().unsaved, isEmpty);
  });

  testWidgets('a passed quiz completes a lesson, and nothing undoes it', (
    tester,
  ) async {
    await start(tester);
    final controller = container.read(progressControllerProvider.notifier);
    controller.recordQuiz(
      'lesson',
      shown: const LessonProgress(watchedSeconds: 95, isWatched: true),
      isCompleted: true,
    );
    expect(state().saved['lesson']!.isCompleted, isTrue);
    expect(state().saved['lesson']!.watchedSeconds, 95);

    // A save that the server handled before the quiz, but answers after it.
    progress.openQuizzes.add('lesson');
    add([(start: 0, end: 30)]);
    await tester.pump();
    expect(progress.saved['lesson']!.isCompleted, isFalse);
    expect(state().saved['lesson']!.isCompleted, isTrue);
  });

  testWidgets('never sends one user\'s progress for another user', (
    tester,
  ) async {
    await start(tester);
    progress.failures.add(const OfflineFailure());
    add([(start: 0, end: 30)]);
    await tester.pump();

    auth.emit(const Registered('member-id', email: 'member@example.com'));
    await tester.pump();
    expect(state().saved, isEmpty);
    expect(state().unsaved, isEmpty);
    await tester.pump(ProgressController.retryDelay * 3);
    expect(progress.calls, hasLength(1));
  });
}
