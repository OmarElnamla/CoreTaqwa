import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/files/course_file.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/managed_course.dart';
import '../domain/youtube_link.dart';
import 'book_editor_screen.dart';
import 'course_status_view.dart';
import 'creator_providers.dart';
import 'due_field.dart';
import 'number_field.dart';
import 'recording_screen.dart';
import 'video_link_field.dart';

/// Title, video and pass mark of a new or existing lesson. A separate quiz has
/// no video.
class LessonEditorScreen extends StatelessWidget {
  const LessonEditorScreen.create({
    required this.courseId,
    required String this.sectionId,
    super.key,
  }) : lessonId = null,
       isNewQuiz = false;

  const LessonEditorScreen.createQuiz({
    required this.courseId,
    required String this.sectionId,
    super.key,
  }) : lessonId = null,
       isNewQuiz = true;

  const LessonEditorScreen.edit({
    required this.courseId,
    required String this.lessonId,
    super.key,
  }) : sectionId = null,
       isNewQuiz = false;

  final String courseId;
  final String? sectionId;
  final String? lessonId;
  final bool isNewQuiz;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EditableCourseLoader(
      courseId: courseId,
      title: l10n.lessonTitle,
      builder: (course) {
        final id = lessonId;
        if (id == null) {
          return _LessonForm(
            course: course,
            sectionId: sectionId,
            isQuiz: isNewQuiz,
          );
        }
        final lesson = course.lesson(id);
        return lesson == null
            ? null
            : lesson.details.isBook
            ? BookForm(course: course, lesson: lesson)
            : _LessonForm(
                course: course,
                lesson: lesson,
                isQuiz: lesson.isQuiz,
              );
      },
    );
  }
}

class _LessonForm extends ConsumerStatefulWidget {
  const _LessonForm({
    required this.course,
    required this.isQuiz,
    this.sectionId,
    this.lesson,
  });

  final ManagedCourse course;

  /// A separate quiz, without a video.
  final bool isQuiz;

  /// Set for a new lesson.
  final String? sectionId;

  /// Set for an existing lesson.
  final ManagedLesson? lesson;

  @override
  ConsumerState<_LessonForm> createState() => _LessonFormState();
}

class _LessonFormState extends ConsumerState<_LessonForm> with SubmitState {
  final _form = GlobalKey<FormState>();
  // What was typed is compared with the first values, not with a later reload.
  late final _initial = widget.lesson?.details;
  late final _initialLink = switch (_initial?.videoId) {
    final id? => linkFromVideoId(id),
    null => '',
  };
  late final _initialPassPercent =
      '${_initial?.passPercent ?? LessonDetails.defaultPassPercent}';

  late final _title = TextEditingController(text: _initial?.title);
  late final _link = TextEditingController(text: _initialLink);
  late final _passPercent = TextEditingController(text: _initialPassPercent);
  late DateTime? _dueAt = _initial?.dueAt?.toLocal();

  @override
  void dispose() {
    _title.dispose();
    _link.dispose();
    _passPercent.dispose();
    super.dispose();
  }

  bool get _isDirty =>
      _title.text != (_initial?.title ?? '') ||
      _link.text != _initialLink ||
      _passPercent.text != _initialPassPercent ||
      _dueAt != _initial?.dueAt?.toLocal();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final details = LessonDetails(
      title: _title.text,
      videoId: widget.isQuiz ? null : videoIdFromLink(_link.text)!,
      passPercent: numberFrom(_passPercent.text)!,
      dueAt: _dueAt,
    );
    final courseId = widget.course.id;
    String? newId;
    final saved = await submit(
      () => ref
          .read(managedCourseProvider(courseId).notifier)
          .run(
            (repository) async => switch (widget.lesson) {
              final lesson? => await repository.updateLesson(
                lesson.id,
                details,
              ),
              null => newId = await repository.addLesson(
                widget.sectionId!,
                details,
              ),
            },
          ),
    );
    if (!saved || !mounted) return;
    // A new quiz is nothing without its questions, so they come next.
    context.go(
      widget.isQuiz && newId != null
          ? Routes.editQuiz(courseId, newId!)
          : Routes.editCourse(courseId),
    );
  }

  Future<void> _deleteRecording(CourseFile file) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.recordingDeleteTitle,
      body: l10n.recordingDeleteBody,
      confirm: l10n.commonDelete,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    await submit(
      () => ref
          .read(managedCourseProvider(widget.course.id).notifier)
          .run((repository) => repository.deleteFile(file)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final direction = widget.course.isArabic
        ? TextDirection.rtl
        : TextDirection.ltr;
    return UnsavedGuard(
      isDirty: _isDirty,
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: FormPage(
          title: widget.isQuiz
              ? l10n.creatorSeparateQuiz
              : widget.lesson == null
              ? l10n.creatorAddLesson
              : l10n.lessonTitle,
          children: [
            if (widget.isQuiz && widget.lesson == null)
              Text(l10n.creatorSeparateQuizIntro),
            TextFormField(
              controller: _title,
              textDirection: direction,
              maxLength: LessonDetails.maxTitle,
              inputFormatters: const [TextLimit(LessonDetails.maxTitle)],
              buildCounter: textLimitCounter(_title, LessonDetails.maxTitle),
              decoration: InputDecoration(labelText: l10n.creatorTitle),
              textInputAction: TextInputAction.next,
              validator: (value) => requiredText(value, l10n),
            ),
            if (!widget.isQuiz)
              VideoLinkField(
                controller: _link,
                label: l10n.creatorLink,
                helper: l10n.creatorLinkHelp,
              ),
            DueField(
              dueAt: _dueAt,
              onChanged: (value) => setState(() => _dueAt = value),
            ),
            NumberField(
              controller: _passPercent,
              label: l10n.creatorPassMark,
              helper: widget.isQuiz ? null : l10n.creatorPassMarkHelp,
              max: 100,
              invalid: l10n.creatorPassMarkInvalid,
            ),
            if (widget.lesson case final lesson?)
              OutlinedButton.icon(
                onPressed: busy
                    ? null
                    : () => context.go(
                        Routes.editQuiz(widget.course.id, lesson.id),
                      ),
                icon: const Icon(Icons.quiz_outlined),
                label: Text(l10n.creatorEditQuiz),
              )
            else if (!widget.isQuiz) ...[
              Text(l10n.creatorQuizLater),
              Text(l10n.recordingLater),
            ],
            if (widget.lesson case final lesson? when !widget.isQuiz)
              ListGroup(
                children: [
                  ListTile(
                    title: Text(l10n.recordingsTitle),
                    subtitle: Text(l10n.recordingsHelp),
                  ),
                  for (final file in lesson.recordings)
                    ListTile(
                      leading: Icon(
                        file.driveId == null
                            ? Icons.download_outlined
                            : Icons.add_to_drive,
                      ),
                      title: CourseText(
                        file.title,
                        isArabic: widget.course.isArabic,
                      ),
                      trailing: IconButton(
                        onPressed: busy ? null : () => _deleteRecording(file),
                        icon: const Icon(Icons.delete_outline),
                        tooltip: l10n.recordingDelete(file.title),
                      ),
                    ),
                  if (lesson.recordings.length < CourseFile.maxRecordings)
                    ListTile(
                      leading: const Icon(Icons.add),
                      title: Text(l10n.recordingAdd),
                      onTap: busy
                          ? null
                          : () => openNewRecording(
                              context,
                              course: widget.course,
                              lessonId: lesson.id,
                            ),
                    ),
                ],
              ),
            if (failure case final failure?) FailureText(failure),
            BusyButton(label: l10n.commonSave, busy: busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
