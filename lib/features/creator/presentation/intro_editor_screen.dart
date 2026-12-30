import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/pictures/picture_picker.dart';
import '../../../core/theme/intro_colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/data/course_file_repository.dart';
import '../../courses/domain/course_intro.dart';
import '../../courses/presentation/course_hero.dart';
import '../domain/managed_course.dart';
import 'color_picker.dart';
import 'course_status_view.dart';
import 'creator_providers.dart';

/// The color, picture and words at the top of a course page, with a preview.
class IntroEditorScreen extends StatelessWidget {
  const IntroEditorScreen({required this.courseId, super.key});

  final String courseId;

  @override
  Widget build(BuildContext context) => EditableCourseLoader(
    courseId: courseId,
    title: AppLocalizations.of(context).introTitle,
    builder: (course) => _IntroForm(course: course),
  );
}

class _IntroForm extends ConsumerStatefulWidget {
  const _IntroForm({required this.course});

  final ManagedCourse course;

  @override
  ConsumerState<_IntroForm> createState() => _IntroFormState();
}

class _IntroFormState extends ConsumerState<_IntroForm> with SubmitState {
  final _form = GlobalKey<FormState>();
  late final _initial = widget.course.intro ?? const CourseIntro();
  late var _color = _initial.color;
  late var _coverPath = _initial.coverPath;
  late final _tagline = TextEditingController(text: _initial.tagline);
  late final _audience = TextEditingController(text: _initial.audience);
  late final _outcomes = TextEditingController(
    text: _initial.outcomes.join('\n'),
  );

  @override
  void dispose() {
    _tagline.dispose();
    _audience.dispose();
    _outcomes.dispose();
    super.dispose();
  }

  CourseIntro get _intro => CourseIntro(
    color: _color,
    tagline: _tagline.text.trim(),
    audience: _audience.text.trim(),
    outcomes: [
      for (final line in _outcomes.text.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ],
    coverPath: _coverPath,
  );

  bool get _isDirty =>
      _color != _initial.color ||
      _coverPath != _initial.coverPath ||
      _tagline.text != _initial.tagline ||
      _audience.text != _initial.audience ||
      _outcomes.text != _initial.outcomes.join('\n');

  Future<void> _chooseColor() async {
    final color = await showColorPicker(context, _color.background(context));
    if (color == null || !mounted) return;
    setState(() => _color = IntroColor.custom(color));
  }

  Future<void> _chooseCover() async {
    await submit(() async {
      final picked = await ref.read(coverPickerProvider)();
      if (picked == null || !mounted) return;
      final crop = ref.read(pictureCropperProvider);
      final png = await crop(context, picked, CropShape.cover);
      if (png == null || !mounted) return;
      final path = await ref
          .read(courseFileRepositoryProvider)
          .uploadCover(widget.course.id, png);
      if (mounted) setState(() => _coverPath = path);
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await submit(
      () => ref
          .read(managedCourseProvider(widget.course.id).notifier)
          .run((repository) => repository.saveIntro(widget.course.id, _intro)),
    );
    if (saved && mounted) context.go(Routes.editCourse(widget.course.id));
  }

  String? _checkOutcomes(AppLocalizations l10n) {
    final lines = _intro.outcomes;
    return lines.length > CourseIntro.maxOutcomes ||
            lines.any((line) => line.runes.length > CourseIntro.maxOutcome)
        ? l10n.introOutcomesInvalid(
            CourseIntro.maxOutcomes,
            CourseIntro.maxOutcome,
          )
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = widget.course.isArabic;
    final direction = isArabic ? TextDirection.rtl : TextDirection.ltr;
    return UnsavedGuard(
      isDirty: _isDirty,
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: FormPage(
          title: l10n.introTitle,
          children: [
            Text(l10n.introHelp),
            CourseHero(
              title: widget.course.details.title,
              isArabic: isArabic,
              intro: _intro,
            ),
            Text(
              l10n.introColor,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Wrap(
              spacing: Spacing.sm,
              runSpacing: Spacing.xs,
              children: [
                for (final (color, label) in [
                  (IntroColor.teal, l10n.introColorTeal),
                  (IntroColor.blue, l10n.introColorBlue),
                  (IntroColor.plum, l10n.introColorPlum),
                  (IntroColor.clay, l10n.introColorClay),
                  (IntroColor.olive, l10n.introColorOlive),
                  (IntroColor.slate, l10n.introColorSlate),
                ])
                  ChoiceChip(
                    selected: color == _color,
                    onSelected: (_) => setState(() => _color = color),
                    avatar: Icon(
                      Icons.circle,
                      color: color.foreground(context),
                    ),
                    showCheckmark: false,
                    label: Text(label),
                  ),
                ChoiceChip(
                  selected: !_color.isPreset,
                  onSelected: (_) => _chooseColor(),
                  avatar: _color.isPreset
                      ? const Icon(Icons.palette_outlined)
                      : Icon(Icons.circle, color: _color.background(context)),
                  showCheckmark: false,
                  label: Text(l10n.introColorOwn),
                ),
              ],
            ),
            OutlinedButton.icon(
              onPressed: busy ? null : _chooseCover,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(
                _coverPath == null ? l10n.introCoverAdd : l10n.introCoverChange,
              ),
            ),
            if (_coverPath != null)
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() => _coverPath = null),
                child: Text(l10n.introCoverRemove),
              ),
            Text(
              l10n.introCoverRule,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            TextFormField(
              controller: _tagline,
              textDirection: direction,
              maxLength: CourseIntro.maxTagline,
              inputFormatters: const [TextLimit(CourseIntro.maxTagline)],
              buildCounter: textLimitCounter(_tagline, CourseIntro.maxTagline),
              decoration: InputDecoration(
                labelText: l10n.introTagline,
                helperText: l10n.introTaglineHelp,
              ),
            ),
            TextFormField(
              controller: _outcomes,
              textDirection: direction,
              keyboardType: TextInputType.multiline,
              minLines: 3,
              maxLines: 8,
              decoration: InputDecoration(
                labelText: l10n.introOutcomes,
                helperText: l10n.introOutcomesHelp(CourseIntro.maxOutcomes),
                helperMaxLines: 3,
                errorMaxLines: 3,
                alignLabelWithHint: true,
              ),
              validator: (_) => _checkOutcomes(l10n),
            ),
            TextFormField(
              controller: _audience,
              textDirection: direction,
              maxLength: CourseIntro.maxAudience,
              inputFormatters: const [TextLimit(CourseIntro.maxAudience)],
              buildCounter: textLimitCounter(
                _audience,
                CourseIntro.maxAudience,
              ),
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: l10n.introAudience,
                alignLabelWithHint: true,
              ),
            ),
            if (failure case final failure?) FailureText(failure),
            BusyButton(label: l10n.commonSave, busy: busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
