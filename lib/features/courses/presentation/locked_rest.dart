import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/course.dart';

/// Says which quiz opens the rest of the course. Shows nothing when nothing is
/// hidden.
class LockedRest extends StatelessWidget {
  const LockedRest({required this.course, super.key});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final gate = course.gate;
    if (gate == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.lg),
      child: Row(
        spacing: Spacing.sm,
        children: [
          Icon(Icons.lock_outline, color: theme.colorScheme.onSurfaceVariant),
          Expanded(
            child: Text(
              AppLocalizations.of(context)
                  .courseNextLocked(course.hiddenCount, gate.title),
            ),
          ),
        ],
      ),
    );
  }
}
