import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/managed_course.dart';
import 'number_field.dart';

/// Reads hours and minutes. Null when both are empty or zero.
int? courseMinutesFrom(String hours, String minutes) {
  final total = (numberFrom(hours) ?? 0) * 60 + (numberFrom(minutes) ?? 0);
  return total == 0 ? null : total;
}

/// How long a course takes, as its creator says.
class CourseTimeField extends StatelessWidget {
  const CourseTimeField({
    required this.hours,
    required this.minutes,
    this.help,
    super.key,
  });

  final TextEditingController hours;
  final TextEditingController minutes;

  /// Instead of the usual explanation.
  final String? help;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [
        Text(l10n.creatorTime),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Spacing.md,
          children: [
            Expanded(
              child: NumberField(
                controller: hours,
                label: l10n.creatorHours,
                min: 0,
                max: CourseDetails.maxHours,
                invalid: l10n.creatorTimeInvalid(CourseDetails.maxHours),
                isRequired: false,
              ),
            ),
            Expanded(
              child: NumberField(
                controller: minutes,
                label: l10n.creatorMinutes,
                min: 0,
                max: 59,
                invalid: l10n.creatorTimeInvalid(59),
                isRequired: false,
              ),
            ),
          ],
        ),
        Text(
          help ?? l10n.creatorTimeHelp,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
