import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/managed_course.dart';
import '../domain/youtube_link.dart';
import 'course_schedule_fields.dart';
import 'course_status_view.dart';
import 'course_time_field.dart';
import 'creator_providers.dart';
import 'video_link_field.dart';

/// Title, description, language, trailer and schedule of a new or existing
/// course.
class CourseFormScreen extends StatelessWidget {
  const CourseFormScreen({this.courseId, super.key});

  /// Null for a new course.
  final String? courseId;

  @override
  Widget build(BuildContext context) {
    final id = courseId;
    if (id == null) return const _CourseForm(courseId: null, initial: null);
    return EditableCourseLoader(
      courseId: id,
      title: AppLocalizations.of(context).creatorDetails,
      builder: (course) => _CourseForm(courseId: id, initial: course.details),
    );
  }
}

class _CourseForm extends ConsumerStatefulWidget {
  const _CourseForm({required this.courseId, required this.initial});

  final String? courseId;
  final CourseDetails? initial;

  @override
  ConsumerState<_CourseForm> createState() => _CourseFormState();
}

class _CourseFormState extends ConsumerState<_CourseForm> with SubmitState {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );
  late final _initialTrailer = switch (widget.initial?.trailerVideoId) {
    final id? => linkFromVideoId(id),
    null => '',
  };
  late final _trailer = TextEditingController(text: _initialTrailer);
  late final _initialOpensAt = widget.initial?.opensAt?.toLocal();
  late DateTime? _opensAt = _initialOpensAt;
  late final _initialClosing = _closingInput();
  late final _closing = _closingInput();
  late final _initialHours = _part(widget.initial?.minutes, (m) => m ~/ 60);
  late final _initialMinutes = _part(widget.initial?.minutes, (m) => m % 60);
  late final _hours = TextEditingController(text: _initialHours);
  late final _minutes = TextEditingController(text: _initialMinutes);
  late bool _isArabic;
  late bool _initialIsArabic;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isReady) return;
    _isReady = true;
    // A new course most likely uses the language of the app.
    _initialIsArabic =
        widget.initial?.isArabic ??
        Localizations.localeOf(context).languageCode == 'ar';
    _isArabic = _initialIsArabic;
  }

  var _isReady = false;

  ClosingInput _closingInput() => ClosingInput(
    days: widget.initial?.openDays,
    at: widget.initial?.closesAt,
  );

  static String _part(int? total, int Function(int) part) =>
      total == null ? '' : '${part(total)}';

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _trailer.dispose();
    _initialClosing.dispose();
    _closing.dispose();
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  bool get _isDirty =>
      _title.text != (widget.initial?.title ?? '') ||
      _description.text != (widget.initial?.description ?? '') ||
      _trailer.text != _initialTrailer ||
      _opensAt != _initialOpensAt ||
      _closing.isLimited != _initialClosing.isLimited ||
      _closing.openDays != _initialClosing.openDays ||
      _closing.closesAt != _initialClosing.closesAt ||
      _hours.text != _initialHours ||
      _minutes.text != _initialMinutes ||
      _isArabic != _initialIsArabic;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final details = CourseDetails(
      title: _title.text,
      description: _description.text,
      isArabic: _isArabic,
      trailerVideoId: videoIdFromLink(_trailer.text),
      opensAt: _opensAt,
      openDays: _closing.openDays,
      closesAt: _closing.closesAt,
      minutes: courseMinutesFrom(_hours.text, _minutes.text),
    );
    var id = widget.courseId;
    final saved = await submit(() async {
      if (id case final existing?) {
        await ref
            .read(managedCourseProvider(existing).notifier)
            .run((repository) => repository.updateCourse(existing, details));
      } else {
        id = await ref.read(ownCoursesProvider.notifier).create(details);
      }
    });
    if (saved && mounted) context.go(Routes.editCourse(id!));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final direction = _isArabic ? TextDirection.rtl : TextDirection.ltr;
    return UnsavedGuard(
      isDirty: _isDirty,
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: FormPage(
          title: widget.courseId == null
              ? l10n.creatorNewCourse
              : l10n.creatorDetails,
          children: [
            Text(l10n.creatorCourseLanguage),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: true, label: Text(l10n.languageArabic)),
                ButtonSegment(value: false, label: Text(l10n.languageEnglish)),
              ],
              selected: {_isArabic},
              onSelectionChanged: (selection) =>
                  setState(() => _isArabic = selection.single),
            ),
            TextFormField(
              controller: _title,
              textDirection: direction,
              maxLength: CourseDetails.maxTitle,
              inputFormatters: const [TextLimit(CourseDetails.maxTitle)],
              buildCounter: textLimitCounter(_title, CourseDetails.maxTitle),
              decoration: InputDecoration(labelText: l10n.creatorTitle),
              textInputAction: TextInputAction.next,
              validator: (value) =>
                  (value ?? '').trim().length < CourseDetails.minTitle
                  ? l10n.creatorTitleTooShort
                  : null,
            ),
            TextFormField(
              controller: _description,
              textDirection: direction,
              maxLength: CourseDetails.maxDescription,
              inputFormatters: const [TextLimit(CourseDetails.maxDescription)],
              buildCounter: textLimitCounter(
                _description,
                CourseDetails.maxDescription,
              ),
              minLines: 3,
              maxLines: 8,
              decoration: InputDecoration(
                labelText: l10n.creatorDescription,
                alignLabelWithHint: true,
              ),
            ),
            CourseTimeField(hours: _hours, minutes: _minutes),
            VideoLinkField(
              controller: _trailer,
              label: l10n.creatorTrailer,
              helper: l10n.creatorTrailerHelp,
              isRequired: false,
            ),
            OpeningField(
              opensAt: _opensAt,
              onChanged: (value) => setState(() => _opensAt = value),
            ),
            ClosingField(
              input: _closing,
              opensAt: _opensAt,
              onChanged: () => setState(() {}),
            ),
            if (widget.courseId == null) ...[
              Text(l10n.creatorTermsIntro),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  // On top of this form, so nothing typed is lost.
                  onPressed: () => context.push(Routes.profileTerms),
                  child: Text(l10n.creatorTermsRead),
                ),
              ),
            ],
            if (failure case final failure?) FailureText(failure),
            BusyButton(label: l10n.commonSave, busy: busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
