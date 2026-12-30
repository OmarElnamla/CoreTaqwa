import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';
import 'reminder_controller.dart';

/// Turns reminders of finish days on or off.
class ReminderSwitch extends ConsumerWidget {
  const ReminderSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SwitchListTile(
      title: Text(l10n.remindersTitle),
      subtitle: Text(l10n.remindersHelp),
      value: ref.watch(reminderControllerProvider),
      onChanged: (on) async {
        final messenger = ScaffoldMessenger.of(context);
        final done = await ref
            .read(reminderControllerProvider.notifier)
            .turn(on: on);
        if (!done) {
          messenger.showSnackBar(SnackBar(content: Text(l10n.remindersDenied)));
        }
      },
    );
  }
}
