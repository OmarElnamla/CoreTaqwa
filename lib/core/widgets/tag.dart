import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

enum TagTone { neutral, primary, time, error }

/// A small rounded label, for example "4 lessons". Color is never its only
/// meaning.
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
      TagTone.neutral => (colors.surfaceContainerHigh, colors.onSurface),
      TagTone.primary => (colors.primaryContainer, colors.onPrimaryContainer),
      TagTone.time => (colors.tertiaryContainer, colors.onTertiaryContainer),
      TagTone.error => (colors.errorContainer, colors.onErrorContainer),
    };
    return DecoratedBox(
      decoration: BoxDecoration(color: background, borderRadius: Radii.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.sm + Spacing.xs / 2,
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
