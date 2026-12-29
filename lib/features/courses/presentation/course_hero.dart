import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/course_file_repository.dart';
import '../domain/course_intro.dart';

/// The top of a course page in the color, and with the picture and words, that
/// the creator chose.
class CourseHero extends StatelessWidget {
  const CourseHero({
    required this.title,
    required this.isArabic,
    required this.intro,
    this.children = const [],
    super.key,
  });

  final String title;

  /// The language of the course.
  final bool isArabic;
  final CourseIntro intro;

  /// Shown below the words, for example the creator.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = intro.color.foreground(context);
    return ClipRRect(
      borderRadius: Radii.lg,
      child: ColoredBox(
        color: intro.color.background(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (intro.coverPath case final path?) CourseCover(path: path),
            Padding(
              padding: const EdgeInsets.all(Spacing.lg),
              child: IconTheme.merge(
                data: IconThemeData(color: foreground),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: foreground),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Spacing.sm,
                    children: [
                      CourseText(
                        title,
                        isArabic: isArabic,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: foreground,
                        ),
                      ),
                      if (intro.tagline.isNotEmpty)
                        CourseText(
                          intro.tagline,
                          isArabic: isArabic,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: foreground,
                          ),
                        ),
                      ...children,
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The creator's own picture. It is decoration, so a picture that does not
/// load is simply left out.
class CourseCover extends ConsumerWidget {
  const CourseCover({required this.path, super.key});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(coverProvider(path));
    if (value.hasError && !value.isLoading) return const SizedBox.shrink();
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: switch (value.value) {
        final bytes? => Image.memory(
          bytes,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
        null => const SizedBox.shrink(),
      },
    );
  }
}

/// What learners will know, and who the course is for.
class CourseOutcomes extends StatelessWidget {
  const CourseOutcomes({
    required this.intro,
    required this.isArabic,
    super.key,
  });

  final CourseIntro intro;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    if (intro.outcomes.isEmpty && intro.audience.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: [
            if (intro.outcomes.isNotEmpty) ...[
              Semantics(
                header: true,
                child: Text(
                  l10n.introOutcomes,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              for (final outcome in intro.outcomes)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Spacing.sm,
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    Expanded(child: CourseText(outcome, isArabic: isArabic)),
                  ],
                ),
            ],
            if (intro.audience.isNotEmpty) ...[
              if (intro.outcomes.isNotEmpty) const SizedBox(height: Spacing.xs),
              Semantics(
                header: true,
                child: Text(
                  l10n.introAudience,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              CourseText(intro.audience, isArabic: isArabic),
            ],
          ],
        ),
      ),
    );
  }
}
