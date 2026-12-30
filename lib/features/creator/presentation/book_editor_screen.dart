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
import '../../lessons/presentation/book_reader_screen.dart';
import '../domain/managed_course.dart';
import 'course_status_view.dart';
import 'creator_providers.dart';
import 'due_field.dart';
import 'file_source_field.dart';
import 'number_field.dart';
import 'reading_time_field.dart';
import 'unlocks_next_field.dart';

/// A new book in a section.
class NewBookScreen extends StatelessWidget {
  const NewBookScreen({
    required this.courseId,
    required this.sectionId,
    super.key,
  });

  final String courseId;
  final String sectionId;

  @override
  Widget build(BuildContext context) => EditableCourseLoader(
    courseId: courseId,
    title: AppLocalizations.of(context).bookAdd,
    builder: (course) => BookForm(course: course, sectionId: sectionId),
  );
}

/// The title, file and finish day of a book.
class BookForm extends ConsumerStatefulWidget {
  const BookForm({
    required this.course,
    this.sectionId,
    this.lesson,
    super.key,
  });

  final ManagedCourse course;

  /// Set for a new book.
  final String? sectionId;

  /// Set for an existing book.
  final ManagedLesson? lesson;

  @override
  ConsumerState<BookForm> createState() => _BookFormState();
}

class _BookFormState extends ConsumerState<BookForm> with SubmitState {
  final _form = GlobalKey<FormState>();
  final _source = FileSource();
  late final _time = ReadingTimeInput(_initial?.readingTime);
  late final _initial = widget.lesson?.details;
  late final _initialPassPercent =
      '${_initial?.passPercent ?? LessonDetails.defaultPassPercent}';
  late final _title = TextEditingController(text: _initial?.title);
  late final _passPercent = TextEditingController(text: _initialPassPercent);
  late var _isSingleAttempt = _initial?.isSingleAttempt ?? false;
  late var _unlocksNext = _initial?.unlocksNext ?? false;
  late DateTime? _dueAt = _initial?.dueAt?.toLocal();
  late var _isReplacing = widget.lesson?.book == null;

  /// The lesson of a new book whose file could not be added yet.
  String? _createdId;

  @override
  void dispose() {
    _title.dispose();
    _passPercent.dispose();
    _source.dispose();
    _time.dispose();
    super.dispose();
  }

  bool get _isDirty =>
      _title.text != (_initial?.title ?? '') ||
      _passPercent.text != _initialPassPercent ||
      _isSingleAttempt != (_initial?.isSingleAttempt ?? false) ||
      _unlocksNext != (_initial?.unlocksNext ?? false) ||
      _dueAt != _initial?.dueAt?.toLocal() ||
      _time.value != _initial?.readingTime ||
      !_source.isEmpty;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final details = LessonDetails(
      title: _title.text,
      videoId: null,
      isBook: true,
      passPercent: numberFrom(_passPercent.text)!,
      isSingleAttempt: _isSingleAttempt,
      unlocksNext: _unlocksNext,
      dueAt: _dueAt,
      readingTime: _time.value,
    );
    final files = ref.read(courseFileRepositoryProvider);
    final courseId = widget.course.id;
    final saved = await submit(() async {
      // Uploaded first, so that a failed upload leaves no empty book behind.
      final place = _isReplacing
          ? await _source.resolve(files, courseId)
          : null;
      await ref.read(managedCourseProvider(courseId).notifier).run((
        repository,
      ) async {
        var id = widget.lesson?.id ?? _createdId;
        if (id == null) {
          id = _createdId = await repository.addLesson(
            widget.sectionId!,
            details,
          );
        } else {
          await repository.updateLesson(id, details);
        }
        if (place == null) return;
        if (widget.lesson?.book case final old?) {
          await repository.deleteFile(old);
        }
        await repository.addFile(
          id,
          isBook: true,
          title: details.title,
          driveId: place.driveId,
          path: place.path,
        );
      });
    });
    if (saved && mounted) context.go(Routes.editCourse(courseId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = widget.course.isArabic;
    final book = widget.lesson?.book;
    return UnsavedGuard(
      isDirty: _isDirty,
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: FormPage(
          title: widget.lesson == null ? l10n.bookAdd : l10n.bookTitle,
          children: [
            if (widget.lesson == null) Text(l10n.bookAddIntro),
            if (book != null && !_isReplacing) ...[
              ListGroup(
                children: [
                  ListTile(
                    leading: const Icon(Icons.menu_book_outlined),
                    title: CourseText(book.title, isArabic: isArabic),
                    subtitle: Text(l10n.bookOpen),
                    onTap: () => openBookReader(context, file: book),
                  ),
                ],
              ),
              OutlinedButton(
                onPressed: () => setState(() => _isReplacing = true),
                child: Text(l10n.bookReplace),
              ),
            ],
            if (_isReplacing)
              FileSourceField(
                source: _source,
                endings: CourseFile.bookEndings,
                enabled: !busy,
                onChanged: () => setState(() {}),
                onFile: (file) {
                  if (_title.text.trim().isEmpty) {
                    _title.text = file.title.characters
                        .take(LessonDetails.maxTitle)
                        .toString();
                  }
                },
              ),
            TextFormField(
              controller: _title,
              textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
              maxLength: LessonDetails.maxTitle,
              inputFormatters: const [TextLimit(LessonDetails.maxTitle)],
              buildCounter: textLimitCounter(_title, LessonDetails.maxTitle),
              decoration: InputDecoration(labelText: l10n.creatorTitle),
              validator: (value) => requiredText(value, l10n),
            ),
            ReadingTimeField(input: _time, onChanged: () => setState(() {})),
            DueField(
              dueAt: _dueAt,
              onChanged: (value) => setState(() => _dueAt = value),
            ),
            NumberField(
              controller: _passPercent,
              label: l10n.creatorPassMark,
              helper: l10n.creatorPassMarkHelp,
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
              ),
            if (failure case final failure?) FailureText(failure),
            BusyButton(label: l10n.commonSave, busy: busy, onPressed: _save),
            if (busy && _source.file != null)
              Semantics(liveRegion: true, child: Text(l10n.fileUploading)),
          ],
        ),
      ),
    );
  }
}
