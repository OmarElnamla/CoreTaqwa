import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

enum TagTone { neutral, primary, time, error }

/// A small fact with an icon, for example "4 lessons". Only facts that need
/// attention, such as a closing time, get a colored background. Color is never
/// their only meaning.
class Tag extends StatelessWidget {
  const Tag({
    required this.label,
    this.icon,
    this.tone = TagTone.neutral,
    super.key,
  });

  final String label;
  final IconData? icon;
  final TagTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (background, foreground) = switch (tone) {
      TagTone.neutral => (null, colors.onSurfaceVariant),
      TagTone.primary => (colors.primaryContainer, colors.onPrimaryContainer),
      TagTone.time => (colors.tertiaryContainer, colors.onTertiaryContainer),
      TagTone.error => (colors.errorContainer, colors.onErrorContainer),
    };
    return DecoratedBox(
      decoration: BoxDecoration(color: background, borderRadius: Radii.md),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: background == null ? 0 : Spacing.sm + Spacing.xs / 2,
          vertical: Spacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: Spacing.xs,
          children: [
            if (icon case final icon?) Icon(icon, size: 16, color: foreground),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
