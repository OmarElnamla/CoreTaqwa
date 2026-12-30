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
import '../../courses/data/course_file_repository.dart';
import '../domain/managed_course.dart';
import '../domain/youtube_link.dart';
import 'book_editor_screen.dart';
import 'course_status_view.dart';
import 'creator_providers.dart';
import 'due_field.dart';
import 'file_source_field.dart';
import 'number_field.dart';
import 'unlocks_next_field.dart';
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
  late var _isSingleAttempt = _initial?.isSingleAttempt ?? false;
  late var _unlocksNext = _initial?.unlocksNext ?? false;
  late DateTime? _dueAt = _initial?.dueAt?.toLocal();
  final _video = _NewFile(isAudio: false);
  final _audio = _NewFile(isAudio: true);

  /// Set when a new lesson was made, but adding its files failed.
  String? _madeId;

  List<_NewFile> get _newFiles => [
    for (final file in [_video, _audio])
      if (file.isOn) file,
  ];
  List<CourseFile> get _oldFiles => widget.lesson?.recordings ?? const [];

  @override
  void dispose() {
    _title.dispose();
    _link.dispose();
    _passPercent.dispose();
    _video.source.dispose();
    _audio.source.dispose();
    super.dispose();
  }

  bool get _isDirty =>
      _title.text != (_initial?.title ?? '') ||
      _link.text != _initialLink ||
      _passPercent.text != _initialPassPercent ||
      _isSingleAttempt != (_initial?.isSingleAttempt ?? false) ||
      _unlocksNext != (_initial?.unlocksNext ?? false) ||
      _newFiles.isNotEmpty ||
      _dueAt != _initial?.dueAt?.toLocal();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final videoId = widget.isQuiz ? null : videoIdFromLink(_link.text);
    final details = LessonDetails(
      title: _title.text,
      videoId: videoId,
      isMedia: !widget.isQuiz && videoId == null,
      passPercent: numberFrom(_passPercent.text)!,
      isSingleAttempt: _isSingleAttempt,
      unlocksNext: _unlocksNext,
      dueAt: _dueAt,
    );
    final courseId = widget.course.id;
    final files = ref.read(courseFileRepositoryProvider);
    final saved = await submit(() async {
      // Uploads first, so that a slow connection leaves no half lesson.
      final places = [
        for (final file in _newFiles)
          (file, await file.source.resolve(files, courseId)),
      ];
      await ref.read(managedCourseProvider(courseId).notifier).run((
        repository,
      ) async {
        final String id;
        if (widget.lesson?.id ?? _madeId case final oldId?) {
          id = oldId;
          await repository.updateLesson(id, details);
        } else {
          id = _madeId = await repository.addLesson(widget.sectionId!, details);
        }
        for (final (file, place) in places) {
          if (file.isSaved) continue;
          final name = file.source.isDrive ? '' : file.source.file!.title;
          await repository.addFile(
            id,
            isBook: false,
            isAudio: file.isAudio,
            title: (name.isEmpty ? details.title : name).characters
                .take(CourseFile.maxTitle)
                .toString(),
            driveId: place.driveId,
            path: place.path,
          );
          file.isSaved = true;
        }
      });
    });
    if (!saved || !mounted) return;
    // A new quiz is nothing without its questions, so they come next.
    context.go(
      widget.isQuiz && _madeId != null
          ? Routes.editQuiz(courseId, _madeId!)
          : Routes.editCourse(courseId),
    );
  }

  /// A YouTube link, own files, or both.
  List<Widget> _sources(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return [
      Semantics(
        header: true,
        child: Text(l10n.creatorSources, style: theme.textTheme.titleMedium),
      ),
      Text(l10n.creatorSourcesHelp),
      VideoLinkField(
        controller: _link,
        label: l10n.creatorLink,
        helper: l10n.creatorLinkHelp,
        isRequired: false,
      ),
      if (_oldFiles.isNotEmpty)
        ListGroup(
          children: [
            ListTile(
              title: Text(l10n.recordingsTitle),
              subtitle: Text(l10n.recordingsHelp),
            ),
            for (final file in _oldFiles)
              ListTile(
                leading: Icon(
                  file.isAudio
                      ? Icons.headphones_outlined
                      : Icons.movie_outlined,
                ),
                title: CourseText(file.title, isArabic: widget.course.isArabic),
                trailing: IconButton(
                  onPressed: busy ? null : () => _deleteRecording(file),
                  icon: const Icon(Icons.delete_outline),
                  tooltip: l10n.recordingDelete(file.title),
                ),
              ),
          ],
        ),
      for (final (file, label) in [
        (_video, l10n.creatorVideoFile),
        (_audio, l10n.creatorAudioFile),
      ]) ...[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: file.isOn,
          onChanged: busy ? null : (value) => setState(() => file.isOn = value),
          title: Text(label),
        ),
        if (file.isOn && !file.isAudio) Text(l10n.creatorVideoDriveHelp),
        if (file.isOn)
          FileSourceField(
            source: file.source,
            endings: file.isAudio ? CourseFile.audioEndings : const [],
            enabled: !busy,
            onChanged: () => setState(() {}),
          ),
      ],
      if (_newFiles.isNotEmpty)
        Text(l10n.creatorFileRule, style: theme.textTheme.bodySmall),
      FormField<void>(
        validator: (_) => _sourceProblem(l10n),
        builder: (field) => switch (field.errorText) {
          final error? => Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
          null => const SizedBox.shrink(),
        },
      ),
    ];
  }

  String? _sourceProblem(AppLocalizations l10n) {
    final count = _oldFiles.length + _newFiles.length;
    if (count > CourseFile.maxRecordings) {
      return l10n.creatorTooManyFiles(CourseFile.maxRecordings);
    }
    return count == 0 && _link.text.trim().isEmpty
        ? l10n.creatorSourceMissing
        : null;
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
            if (!widget.isQuiz) ..._sources(l10n),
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
            SwitchListTile(
              value: _isSingleAttempt,
              onChanged: (value) => setState(() => _isSingleAttempt = value),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.quizSingleAttempt),
              subtitle: Text(l10n.creatorSingleAttemptHelp),
            ),
            UnlocksNextField(
              value: _unlocksNext,
              isSingleAttempt: _isSingleAttempt,
              onChanged: (value) => setState(() => _unlocksNext = value),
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
            else if (!widget.isQuiz)
              Text(l10n.creatorQuizLater),
            if (failure case final failure?) FailureText(failure),
            BusyButton(label: l10n.commonSave, busy: busy, onPressed: _save),
            if (busy && _newFiles.any((file) => !file.source.isDrive))
              Semantics(liveRegion: true, child: Text(l10n.fileUploading)),
          ],
        ),
      ),
    );
  }
}

/// A file that will be added when the lesson is saved.
class _NewFile {
  _NewFile({required this.isAudio});

  final bool isAudio;

  /// Videos are too large for the server, so they stay on Google Drive.
  late final source = FileSource()..isDrive = !isAudio;
  bool isOn = false;
  bool isSaved = false;
}
