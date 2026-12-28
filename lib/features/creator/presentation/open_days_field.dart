import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/managed_course.dart';
import 'number_field.dart';

/// Whether a course closes by itself, and after how many days.
class OpenDaysField extends StatelessWidget {
  const OpenDaysField({
    required this.controller,
    required this.isLimited,
    required this.onChanged,
    this.explanation,
    super.key,
  });

  /// The number of days, kept while the limit is off.
  final TextEditingController controller;
  final bool isLimited;
  final ValueChanged<bool> onChanged;
  final String? explanation;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [
        SwitchListTile(
          value: isLimited,
          onChanged: onChanged,
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.creatorLimited),
          subtitle: explanation == null ? null : Text(explanation!),
        ),
        if (isLimited)
          NumberField(
            controller: controller,
            label: l10n.creatorDays,
            max: CourseDetails.maxOpenDays,
            invalid: l10n.creatorDaysInvalid,
          ),
      ],
    );
  }
}

/// Asks how long a closed course opens again. Null means cancel, and null
/// `days` means without a limit.
Future<({int? days})?> showOpenAgainDialog(
  BuildContext context, {
  required int? days,
}) => showDialog<({int? days})>(
  context: context,
  builder: (_) => _OpenAgainDialog(days: days ?? CourseDetails.defaultOpenDays),
);

class _OpenAgainDialog extends StatefulWidget {
  const _OpenAgainDialog({required this.days});

  final int days;

  @override
  State<_OpenAgainDialog> createState() => _OpenAgainDialogState();
}

class _OpenAgainDialogState extends State<_OpenAgainDialog> {
  final _form = GlobalKey<FormState>();
  late final _days = TextEditingController(text: '${widget.days}');
  var _isLimited = true;

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, (days: _isLimited ? numberFrom(_days.text) : null));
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
            OpenDaysField(
              controller: _days,
              isLimited: _isLimited,
              onChanged: (value) => setState(() => _isLimited = value),
            ),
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
