import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/managed_course.dart';

/// The language of a course, which can differ from the app language.
class CourseLanguageField extends StatelessWidget {
  const CourseLanguageField({
    required this.isArabic,
    required this.onChanged,
    super.key,
  });

  final bool isArabic;

  /// Null while it cannot be changed.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SegmentedButton<bool>(
      segments: [
        ButtonSegment(value: true, label: Text(l10n.languageArabic)),
        ButtonSegment(value: false, label: Text(l10n.languageEnglish)),
      ],
      selected: {isArabic},
      onSelectionChanged: onChanged == null
          ? null
          : (selection) => onChanged!(selection.single),
    );
  }
}

class CourseTitleField extends StatelessWidget {
  const CourseTitleField({
    required this.controller,
    required this.isArabic,
    super.key,
  });

  final TextEditingController controller;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      controller: controller,
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      maxLength: CourseDetails.maxTitle,
      inputFormatters: const [TextLimit(CourseDetails.maxTitle)],
      buildCounter: textLimitCounter(controller, CourseDetails.maxTitle),
      decoration: InputDecoration(labelText: l10n.creatorTitle),
      textInputAction: TextInputAction.next,
      validator: (value) => (value ?? '').trim().length < CourseDetails.minTitle
          ? l10n.creatorTitleTooShort
          : null,
    );
  }
}

class CourseDescriptionField extends StatelessWidget {
  const CourseDescriptionField({
    required this.controller,
    required this.isArabic,
    super.key,
  });

  final TextEditingController controller;
  final bool isArabic;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
    maxLength: CourseDetails.maxDescription,
    inputFormatters: const [TextLimit(CourseDetails.maxDescription)],
    buildCounter: textLimitCounter(controller, CourseDetails.maxDescription),
    minLines: 3,
    maxLines: 8,
    decoration: InputDecoration(
      labelText: AppLocalizations.of(context).creatorDescription,
      alignLabelWithHint: true,
    ),
  );
}
