import 'package:material_ui/material_ui.dart';

import '../../../core/files/reading_time.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'number_field.dart';

/// What is typed in a [ReadingTimeField].
class ReadingTimeInput {
  ReadingTimeInput(ReadingTime? initial)
    : isHours =
          initial == null || (initial.from % 60 == 0 && initial.to % 60 == 0) {
    if (initial == null) return;
    final unit = isHours ? 60 : 1;
    from.text = '${initial.from ~/ unit}';
    to.text = '${initial.to ~/ unit}';
  }

  /// The server takes at most 100 hours.
  static const maxHours = 100;
  static const maxMinutes = 999;

  final from = TextEditingController();
  final to = TextEditingController();
  bool isHours;

  int get max => isHours ? maxHours : maxMinutes;

  /// Null until both numbers are there.
  ReadingTime? get value {
    final (first, last) = (numberFrom(from.text), numberFrom(to.text));
    if (first == null || last == null) return null;
    final unit = isHours ? 60 : 1;
    return (from: first * unit, to: last * unit);
  }

  void dispose() {
    from.dispose();
    to.dispose();
  }
}

/// About how long a book takes to read, for example from 1 to 3 hours.
class ReadingTimeField extends StatelessWidget {
  const ReadingTimeField({
    required this.input,
    required this.onChanged,
    super.key,
  });

  final ReadingTimeInput input;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [
        Text(l10n.bookTime, style: theme.textTheme.titleSmall),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(l10n.creatorMinutes)),
            ButtonSegment(value: true, label: Text(l10n.creatorHours)),
          ],
          selected: {input.isHours},
          onSelectionChanged: (chosen) {
            input.isHours = chosen.single;
            onChanged();
          },
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Spacing.md,
          children: [
            Expanded(
              child: NumberField(
                controller: input.from,
                label: l10n.bookTimeFrom,
                max: input.max,
                invalid: l10n.bookTimeInvalid(input.max),
              ),
            ),
            Expanded(
              child: NumberField(
                controller: input.to,
                label: l10n.bookTimeTo,
                // Never less than the first number.
                min: (numberFrom(input.from.text) ?? 1).clamp(1, input.max),
                max: input.max,
                invalid: l10n.bookTimeToInvalid,
              ),
            ),
          ],
        ),
        Text(l10n.bookTimeHelp, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
