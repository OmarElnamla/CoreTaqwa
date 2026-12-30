import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../domain/quiz.dart';

/// One answer of a question. Needs a RadioGroup above it.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    required this.choice,
    required this.isArabic,
    required this.isChosen,
    required this.enabled,
    super.key,
  });

  final AnswerChoice choice;
  final bool isArabic;
  final bool isChosen;
  final bool enabled;

  static const _minHeight = 56.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AnimatedContainer(
      duration: Motion.quick(context),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isChosen
            ? colors.primaryContainer
            : colors.surfaceContainerLowest,
        borderRadius: Radii.md,
      ),
      // In front, so that a thicker border does not push the text.
      foregroundDecoration: BoxDecoration(
        borderRadius: Radii.md,
        border: isChosen
            ? Border.all(color: colors.primary, width: 2)
            : Border.all(color: colors.outline),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: RadioListTile<String>(
          value: choice.id,
          enabled: enabled,
          minTileHeight: _minHeight,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: Spacing.sm,
            vertical: Spacing.xs,
          ),
          title: CourseText(
            choice.label,
            isArabic: isArabic,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: isChosen ? colors.onPrimaryContainer : colors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
