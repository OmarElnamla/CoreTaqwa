import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/paged_list.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/study_repository.dart';
import '../domain/study.dart';

final streakProvider = FutureProvider.autoDispose<Streak?>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return null;
  return ref.watch(studyRepositoryProvider).fetchStreak();
});

/// What is left to practise, for My Learning.
final mistakesProvider = FutureProvider.autoDispose<List<Mistake>>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return const [];
  return ref.watch(studyRepositoryProvider).fetchMistakes();
});

/// The questions of one round. It does not change while the round runs.
final practiceProvider = FutureProvider.autoDispose<List<Mistake>>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return const [];
  return ref.watch(studyRepositoryProvider).fetchMistakes();
});

/// The user's note about a lesson, by lesson ID.
final noteProvider = FutureProvider.autoDispose.family<String?, String>((
  ref,
  lessonId,
) async {
  if (ref.watch(currentUserIdProvider) == null) return null;
  return ref.watch(studyRepositoryProvider).fetchNote(lessonId);
});

final notesProvider =
    AsyncNotifierProvider.autoDispose<Notes, PagedList<LessonNote>>(Notes.new);

class Notes extends PagedNotifier<LessonNote> {
  @override
  bool watchDependencies() => ref.watch(currentUserIdProvider) != null;

  @override
  Future<List<LessonNote>> fetchPage({
    required int offset,
    required int limit,
  }) => ref
      .read(studyRepositoryProvider)
      .fetchNotes(offset: offset, limit: limit);

  @override
  String idOf(LessonNote item) => item.lessonId;
}
