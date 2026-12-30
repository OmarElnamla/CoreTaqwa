import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/list_group.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'study_providers.dart';

/// The streak, practice and notes at the top of My Learning. The streak and
/// the number are left out while they are unknown.
class StudyLinks extends ConsumerWidget {
  const StudyLinks({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final streak = ref.watch(streakProvider).value;
    final mistakes = ref.watch(mistakesProvider).value;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Sizes.maxFormWidth),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.md,
            Spacing.md,
            Spacing.md,
            0,
          ),
          child: ListGroup(
            children: [
              if (streak != null)
                ListTile(
                  leading: Icon(
                    streak.isToday
                        ? Icons.event_available_outlined
                        : Icons.calendar_today_outlined,
                  ),
                  title: Text(
                    streak.days == 0
                        ? l10n.streakNone
                        : l10n.streakDays(streak.days),
                  ),
                  subtitle: Text(
                    streak.isToday ? l10n.streakToday : l10n.streakHelp,
                  ),
                ),
              ListTile(
                leading: const Icon(Icons.replay_outlined),
                title: Text(l10n.practiceTitle),
                subtitle: mistakes == null
                    ? null
                    : Text(l10n.practiceCount(mistakes.length)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go(Routes.practice),
              ),
              ListTile(
                leading: const Icon(Icons.sticky_note_2_outlined),
                title: Text(l10n.notesTitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go(Routes.notes),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
