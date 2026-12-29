import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/files/course_file.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/data/course_file_repository.dart';
import '../domain/managed_course.dart';
import 'creator_providers.dart';
import 'file_source_field.dart';

/// Adds the creator's own recording to a lesson, for learners to download.
Future<void> openNewRecording(
  BuildContext context, {
  required ManagedCourse course,
  required String lessonId,
}) => Navigator.push(
  context,
  MaterialPageRoute<void>(
    builder: (_) => NewRecordingScreen(course: course, lessonId: lessonId),
  ),
);

class NewRecordingScreen extends ConsumerStatefulWidget {
  const NewRecordingScreen({
    required this.course,
    required this.lessonId,
    super.key,
  });

  final ManagedCourse course;
  final String lessonId;

  @override
  ConsumerState<NewRecordingScreen> createState() => _NewRecordingScreenState();
}

class _NewRecordingScreenState extends ConsumerState<NewRecordingScreen>
    with SubmitState {
  final _form = GlobalKey<FormState>();
  final _source = FileSource();
  final _title = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _source.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final files = ref.read(courseFileRepositoryProvider);
    final saved = await submit(() async {
      final place = await _source.resolve(files, widget.course.id);
      await ref
          .read(managedCourseProvider(widget.course.id).notifier)
          .run(
            (repository) => repository.addFile(
              widget.lessonId,
              isBook: false,
              title: _title.text,
              driveId: place.driveId,
              path: place.path,
            ),
          );
    });
    if (saved && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return UnsavedGuard(
      isDirty: !_source.isEmpty || _title.text.isNotEmpty,
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: FormPage(
          title: l10n.recordingAdd,
          children: [
            Text(l10n.recordingIntro),
            FileSourceField(
              source: _source,
              endings: CourseFile.recordingEndings,
              enabled: !busy,
              onChanged: () => setState(() {}),
              onFile: (file) {
                if (_title.text.trim().isEmpty) {
                  _title.text = file.title.characters
                      .take(CourseFile.maxTitle)
                      .toString();
                }
              },
            ),
            TextFormField(
              controller: _title,
              textDirection: widget.course.isArabic
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              maxLength: CourseFile.maxTitle,
              inputFormatters: const [TextLimit(CourseFile.maxTitle)],
              buildCounter: textLimitCounter(_title, CourseFile.maxTitle),
              decoration: InputDecoration(labelText: l10n.creatorTitle),
              validator: (value) => requiredText(value, l10n),
            ),
            if (failure case final failure?) FailureText(failure),
            BusyButton(label: l10n.commonSave, busy: busy, onPressed: _save),
            if (busy && !_source.isDrive)
              Semantics(liveRegion: true, child: Text(l10n.fileUploading)),
          ],
        ),
      ),
    );
  }
}
