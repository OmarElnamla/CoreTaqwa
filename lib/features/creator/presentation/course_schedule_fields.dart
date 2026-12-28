import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/closing_tag.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/managed_course.dart';
import 'number_field.dart';

/// 18:00 on the day that is [days] after [from].
DateTime eveningAfter(DateTime from, int days) =>
    DateTime(from.year, from.month, from.day + days, 18);

/// What the creator typed and chose about the closing of a course. A choice
/// that is switched off is kept, in case it is switched on again.
class ClosingInput {
  ClosingInput({int? days, DateTime? at, bool? isLimited})
    : isLimited = isLimited ?? (days != null || at != null),
      isAtTime = at != null,
      at = at?.toLocal(),
      days = TextEditingController(
        text: '${days ?? CourseDetails.defaultOpenDays}',
      );

  final TextEditingController days;

  /// False when the course never closes.
  bool isLimited;

  /// At a chosen time instead of after some days.
  bool isAtTime;
  DateTime? at;

  int? get openDays => isLimited && !isAtTime ? numberFrom(days.text) : null;
  DateTime? get closesAt => isLimited && isAtTime ? at : null;

  void dispose() => days.dispose();
}

/// Whether a course closes by itself, and when.
class ClosingField extends StatelessWidget {
  const ClosingField({
    required this.input,
    required this.onChanged,
    this.opensAt,
    super.key,
  });

  final ClosingInput input;

  /// Called after [input] changed.
  final VoidCallback onChanged;

  /// Null when the course opens right away.
  final DateTime? opensAt;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [
        SwitchListTile(
          value: input.isLimited,
          onChanged: (value) {
            input.isLimited = value;
            onChanged();
          },
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.creatorLimited),
          subtitle: Text(l10n.creatorLimitedBody),
        ),
        if (input.isLimited) ...[
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                label: Text(l10n.creatorCloseAfterDays),
              ),
              ButtonSegment(value: true, label: Text(l10n.creatorCloseAtTime)),
            ],
            selected: {input.isAtTime},
            onSelectionChanged: (selection) {
              input.isAtTime = selection.single;
              input.at ??= eveningAfter(
                opensAt ?? DateTime.now(),
                CourseDetails.defaultOpenDays,
              );
              onChanged();
            },
          ),
          if (input.isAtTime)
            DayAndTimeField(
              label: l10n.creatorClosesAt,
              value: input.at!,
              onChanged: (value) {
                input.at = value;
                onChanged();
              },
              validator: (value) => !value.isAfter(DateTime.now())
                  ? l10n.creatorCloseInPast
                  : opensAt != null && !value.isAfter(opensAt!)
                  ? l10n.creatorCloseBeforeOpening
                  : null,
            )
          else
            NumberField(
              controller: input.days,
              label: l10n.creatorDays,
              max: CourseDetails.maxOpenDays,
              invalid: l10n.creatorDaysInvalid,
            ),
        ],
      ],
    );
  }
}

/// Whether a course waits for a chosen time before it opens. Null means that it
/// opens as soon as it is approved.
class OpeningField extends StatelessWidget {
  const OpeningField({
    required this.opensAt,
    required this.onChanged,
    super.key,
  });

  final DateTime? opensAt;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [
        SwitchListTile(
          value: opensAt != null,
          onChanged: (value) =>
              onChanged(value ? eveningAfter(DateTime.now(), 1) : null),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.creatorOpenLater),
          subtitle: Text(l10n.creatorOpenLaterBody),
        ),
        if (opensAt case final opensAt?)
          DayAndTimeField(
            label: l10n.creatorOpensAt,
            value: opensAt,
            onChanged: onChanged,
          ),
      ],
    );
  }
}

/// Shows a day and a time. Tapping it asks for the day, then for the time.
class DayAndTimeField extends StatelessWidget {
  const DayAndTimeField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.validator,
    super.key,
  });

  final String label;

  /// In the time zone of the phone.
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final String? Function(DateTime value)? validator;

  Future<void> _choose(BuildContext context) async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: value.isBefore(now) ? now : value,
      firstDate: now,
      lastDate: DateTime(now.year + 5, 12, 31),
    );
    if (day == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(value),
    );
    if (time == null || !context.mounted) return;
    onChanged(DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) => FormField<DateTime>(
    validator: (_) => validator?.call(value),
    builder: (field) => Semantics(
      button: true,
      child: InkWell(
        borderRadius: Radii.md,
        onTap: () => _choose(context),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            errorText: field.errorText,
            errorMaxLines: 3,
            suffixIcon: const Icon(Icons.edit_calendar_outlined),
          ),
          child: Text(dayAndTime(value, context)),
        ),
      ),
    ),
  );
}

/// How long a closed course opens again. Both are null for no limit.
typedef OpenAgainChoice = ({int? days, DateTime? closesAt});

/// Null means cancel. [days] is what the creator chose the last time.
Future<OpenAgainChoice?> showOpenAgainDialog(
  BuildContext context, {
  required int? days,
}) => showDialog<OpenAgainChoice>(
  context: context,
  builder: (_) => _OpenAgainDialog(days: days),
);

class _OpenAgainDialog extends StatefulWidget {
  const _OpenAgainDialog({required this.days});

  final int? days;

  @override
  State<_OpenAgainDialog> createState() => _OpenAgainDialogState();
}

class _OpenAgainDialogState extends State<_OpenAgainDialog> {
  final _form = GlobalKey<FormState>();
  late final _closing = ClosingInput(days: widget.days, isLimited: true);

  @override
  void dispose() {
    _closing.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, (
      days: _closing.openDays,
      closesAt: _closing.closesAt,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.creatorOpenAgain),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: [
            Text(l10n.creatorOpenAgainBody),
            ClosingField(input: _closing, onChanged: () => setState(() {})),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        TextButton(onPressed: _confirm, child: Text(l10n.creatorOpenAgain)),
      ],
    );
  }
}
