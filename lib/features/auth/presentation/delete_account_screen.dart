import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/form_page.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/auth_status.dart';
import 'auth_controller.dart';
import 'auth_fields.dart';

/// Says what will be deleted and asks for the password, or for the Google
/// account of someone who has no password.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen>
    with SubmitState {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();

  // Kept from the start, because the status changes while deleting.
  late final bool _hasPassword = switch (ref.read(authControllerProvider)) {
    Registered(:final hasPassword) => hasPassword,
    _ => true,
  };

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (!_form.currentState!.validate()) return;
    // The router leaves this screen as soon as the account is gone.
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).deleteAccountDone;
    final auth = ref.read(authControllerProvider.notifier);
    await submit(() async {
      final deleted = await auth.deleteAccount(
        password: _hasPassword ? _password.text : null,
      );
      if (!deleted) return;
      messenger.showSnackBar(SnackBar(content: Text(message)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Form(
      key: _form,
      child: FormPage(
        title: l10n.deleteAccountTitle,
        children: [
          Text(
            l10n.deleteAccountIntro,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final text in [
            _hasPassword
                ? l10n.deleteAccountProfile
                : l10n.deleteAccountGoogleProfile,
            l10n.deleteAccountProgress,
            l10n.deleteAccountCourses,
          ])
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Spacing.sm,
              children: [
                Icon(Icons.delete_outline, color: colors.error),
                Expanded(child: Text(text)),
              ],
            ),
          Text(l10n.deleteAccountReports),
          if (_hasPassword) ...[
            Text(l10n.deleteAccountPassword),
            PasswordField(controller: _password, onSubmitted: _delete),
          ] else
            Text(l10n.deleteAccountGoogle),
          if (failure case final failure?) FailureText(failure),
          FilledButtonTheme(
            data: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
                minimumSize: Sizes.button,
              ),
            ),
            child: BusyButton(
              label: l10n.deleteAccountConfirm,
              busy: busy,
              onPressed: _delete,
            ),
          ),
        ],
      ),
    );
  }
}
