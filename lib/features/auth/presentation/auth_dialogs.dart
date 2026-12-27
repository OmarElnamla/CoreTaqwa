import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';

enum GuestChoice { proceed, createAccount }

/// Shown before a guest enters an existing account. Null means cancel.
/// [canCreate] is false when a new account is not possible.
Future<GuestChoice?> showTransferWarning(
  BuildContext context, {
  bool canCreate = true,
}) {
  final l10n = AppLocalizations.of(context);
  return _showGuestWarning(
    context,
    title: l10n.warnTransferTitle,
    body: canCreate ? l10n.warnTransferBody : l10n.warnTransferGoogleBody,
    canCreate: canCreate,
    proceed: l10n.warnTransferContinue,
  );
}

/// Shown before a guest leaves the guest session. Null means cancel.
Future<GuestChoice?> showLeaveGuestWarning(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return _showGuestWarning(
    context,
    title: l10n.warnLeaveTitle,
    body: l10n.warnLeaveBody,
    proceed: l10n.warnLeaveConfirm,
  );
}

Future<GuestChoice?> _showGuestWarning(
  BuildContext context, {
  required String title,
  required String body,
  required String proceed,
  bool canCreate = true,
}) => showDialog<GuestChoice>(
  context: context,
  builder: (context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: colors.error),
      title: Text(title),
      content: Text(body),
      scrollable: true,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, GuestChoice.proceed),
          style: TextButton.styleFrom(foregroundColor: colors.error),
          child: Text(proceed),
        ),
        if (canCreate)
          FilledButton(
            onPressed: () => Navigator.pop(context, GuestChoice.createAccount),
            style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
            child: Text(l10n.authCreateAccount),
          ),
      ],
    );
  },
);

Future<bool> showLogOutConfirmation(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      return AlertDialog(
        title: Text(l10n.logOutConfirmTitle),
        content: Text(l10n.logOutConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.authLogOut),
          ),
        ],
      );
    },
  );
  return confirmed ?? false;
}
