import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';

/// Whether learners must pass the quiz before they see what comes after it.
class UnlocksNextField extends StatelessWidget {
  const UnlocksNextField({
    required this.value,
    required this.isSingleAttempt,
    required this.onChanged,
    super.key,
  });

  final bool value;

  /// Then failing is final, which the creator should know.
  final bool isSingleAttempt;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.creatorUnlocksNext),
      subtitle: Text(
        [
          l10n.creatorUnlocksNextHelp,
          if (value && isSingleAttempt) l10n.creatorUnlocksNextOnce,
        ].join('\n'),
      ),
    );
  }
}
