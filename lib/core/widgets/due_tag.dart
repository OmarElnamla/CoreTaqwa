import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import 'closing_tag.dart';
import 'tag.dart';

/// The day an item should be finished, or that this day is over.
class DueTag extends StatelessWidget {
  const DueTag({required this.dueAt, required this.isLate, super.key});

  final DateTime dueAt;
  final bool isLate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final day = dayAndTime(dueAt, context);
    return isLate
        ? Tag(
            icon: Icons.event_busy_outlined,
            tone: TagTone.error,
            label: l10n.dueLate(day),
          )
        : Tag(
            icon: Icons.event_outlined,
            tone: TagTone.time,
            label: l10n.dueBy(day),
          );
  }
}
