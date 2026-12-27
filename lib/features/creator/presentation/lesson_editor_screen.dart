import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../core/widgets/youtube_logo.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_validation.dart';
import '../../lessons/presentation/lesson_player.dart';
import '../domain/managed_course.dart';
import '../domain/youtube_link.dart';
import 'course_status_view.dart';
import 'creator_providers.dart';

/// Title, video and pass mark of a new or existing lesson.
class LessonEditorScreen extends StatelessWidget {
  const LessonEditorScreen.create({
    required this.courseId,
    required String this.sectionId,
    super.key,
  }) : lessonId = null;

  const LessonEditorScreen.edit({
    required this.courseId,
    required String this.lessonId,
    super.key,
  }) : sectionId = null;

  final String courseId;
  final String? sectionId;
  final String? lessonId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EditableCourseLoader(
      courseId: courseId,
      title: l10n.lessonTitle,
      builder: (course) {
        final id = lessonId;
        if (id == null) {
          return _LessonForm(course: course, sectionId: sectionId);
        }
        final lesson = course.lesson(id);
        return lesson == null
            ? null
            : _LessonForm(course: course, lesson: lesson);
      },
    );
  }
}

class _LessonForm extends ConsumerStatefulWidget {
  const _LessonForm({required this.course, this.sectionId, this.lesson});

  final ManagedCourse course;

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
  late final _initialLink = switch (_initial) {
    final details? => linkFromVideoId(details.videoId),
    null => '',
  };
  late final _initialPassPercent =
      '${_initial?.passPercent ?? LessonDetails.defaultPassPercent}';

  late final _title = TextEditingController(text: _initial?.title);
  late final _link = TextEditingController(text: _initialLink);
  late final _passPercent = TextEditingController(text: _initialPassPercent);
  PlayerProblem? _problem;
  String? _previewId;

  @override
  void initState() {
    super.initState();
    _previewId = _initial?.videoId;
  }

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
      _passPercent.text != _initialPassPercent;

  void _onChanged() => setState(() {
    final id = videoIdFromLink(_link.text);
    if (id != _previewId) {
      _previewId = id;
      _problem = null;
    }
  });

  void _onProblem(PlayerProblem problem) {
    if (mounted && problem != _problem) setState(() => _problem = problem);
  }

  int? get _passValue =>
      int.tryParse(AuthValidation.normalizeCode(_passPercent.text));

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    // The message is already shown below the preview.
    if (_problem == PlayerProblem.unavailable) return;
    final details = LessonDetails(
      title: _title.text,
      videoId: videoIdFromLink(_link.text)!,
      passPercent: _passValue!,
    );
    final courseId = widget.course.id;
    final saved = await submit(
      () => ref
          .read(managedCourseProvider(courseId).notifier)
          .run(
            (repository) => switch (widget.lesson) {
              final lesson? => repository.updateLesson(lesson.id, details),
              null => repository.addLesson(widget.sectionId!, details),
            },
          ),
    );
    if (saved && mounted) context.go(Routes.editCourse(courseId));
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
        onChanged: _onChanged,
        child: FormPage(
          title: widget.lesson == null
              ? l10n.creatorAddLesson
              : l10n.lessonTitle,
          children: [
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
            TextFormField(
              controller: _link,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: l10n.creatorLink,
                helperText: l10n.creatorLinkHelp,
              ),
              keyboardType: TextInputType.url,
              autocorrect: false,
              // Explains a bad link as soon as it was pasted.
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (value) => videoIdFromLink(value ?? '') == null
                  ? l10n.creatorLinkInvalid
                  : null,
            ),
            if (_previewId case final videoId?) ...[
              LayoutBuilder(
                builder: (context, constraints) => SizedBox(
                  // YouTube requires at least 200.
                  height: max(200, constraints.maxWidth * 9 / 16),
                  child: ref.watch(lessonPlayerBuilderProvider)(
                    key: ValueKey(videoId),
                    videoId: videoId,
                    onReading: (reading) {
                      if (reading.isPlaying && _problem != null) {
                        setState(() => _problem = null);
                      }
                    },
                    onProblem: _onProblem,
                  ),
                ),
              ),
              YouTubeLogo(videoId: videoId),
            ],
            if (_problem case final problem?)
              Semantics(
                liveRegion: true,
                child: Text(
                  switch (problem) {
                    PlayerProblem.unavailable => l10n.lessonVideoUnavailable,
                    PlayerProblem.notLoaded => l10n.lessonVideoNotLoaded,
                  },
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            TextFormField(
              controller: _passPercent,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: l10n.creatorPassMark,
                helperText: l10n.creatorPassMarkHelp,
              ),
              keyboardType: TextInputType.number,
              validator: (_) {
                final value = _passValue;
                return value == null || value < 1 || value > 100
                    ? l10n.creatorPassMarkInvalid
                    : null;
              },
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
            else
              Text(l10n.creatorQuizLater),
            if (failure case final failure?) FailureText(failure),
            BusyButton(label: l10n.commonSave, busy: busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
