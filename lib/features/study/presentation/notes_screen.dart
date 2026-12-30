import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/failure_message.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/study_repository.dart';
import '../domain/study.dart';
import 'note_section.dart';
import 'study_providers.dart';

/// Every note the user wrote, also about lessons that are gone for now.
class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key});

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    LessonNote note,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.noteDeleteTitle,
      body: l10n.noteDeleteBody,
      confirm: l10n.commonDelete,
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(studyRepositoryProvider).saveNote(note.lessonId, '');
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(asFailure(error), l10n))),
      );
      return;
    }
    if (context.mounted) ref.invalidate(notesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.notesTitle)),
      body: PagedListView(
        value: ref.watch(notesProvider),
        onRefresh: () => ref.refresh(notesProvider.future),
        onLoadMore: () => ref.read(notesProvider.notifier).loadMore(),
        empty: MessageView(
          icon: Icons.sticky_note_2_outlined,
          message: l10n.notesEmpty,
        ),
        itemBuilder: (note) {
          final courseId = note.courseId;
          return Card(
            child: ListTile(
              title: courseId == null
                  ? Text(l10n.noteUnavailable)
                  : CourseText(
                      '${note.lessonTitle}\n${note.courseTitle}',
                      isArabic: note.isArabic,
                    ),
              subtitle: NoteText(note.body),
              trailing: IconButton(
                tooltip: l10n.commonDelete,
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context, ref, note),
              ),
              onTap: courseId == null
                  ? null
                  : () => context.go(
                      Routes.lesson(
                        Routes.course(Routes.learning, courseId),
                        note.lessonId,
                      ),
                    ),
            ),
          );
        },
      ),
    );
  }
}
