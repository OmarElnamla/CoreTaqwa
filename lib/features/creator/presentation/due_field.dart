import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'course_schedule_fields.dart';

/// Whether an item has a day to be finished by, and which.
class DueField extends StatelessWidget {
  const DueField({required this.dueAt, required this.onChanged, super.key});

  final DateTime? dueAt;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [
        SwitchListTile(
          value: dueAt != null,
          onChanged: (value) =>
              onChanged(value ? eveningAfter(DateTime.now(), 7) : null),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.dueSwitch),
          subtitle: Text(l10n.dueSwitchHelp),
        ),
        if (dueAt case final dueAt?)
          DayAndTimeField(
            label: l10n.dueLabel,
            value: dueAt,
            onChanged: onChanged,
          ),
      ],
    );
  }
}
