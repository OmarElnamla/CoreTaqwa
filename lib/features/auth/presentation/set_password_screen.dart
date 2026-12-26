import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/form_page.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/auth_status.dart';
import 'auth_controller.dart';
import 'auth_fields.dart';

/// The last step of creating an account or resetting a password.
class SetPasswordScreen extends ConsumerStatefulWidget {
  const SetPasswordScreen({super.key});

  @override
  ConsumerState<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends ConsumerState<SetPasswordScreen>
    with SubmitState {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  late final bool _isReset = switch (ref.read(authControllerProvider)) {
    PasswordPending(:final isReset) => isReset,
    _ => false,
  };

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await submit(
      () =>
          ref.read(authControllerProvider.notifier).setPassword(_password.text),
    );
    if (saved && mounted) {
      context.go(_isReset ? Routes.home : Routes.nickname);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Form(
      key: _form,
      child: FormPage(
        title: _isReset ? l10n.authNewPassword : l10n.authSetPassword,
        children: [
          PasswordField(controller: _password, onSubmitted: _save, isNew: true),
          if (failure case final failure?) FailureText(failure),
          BusyButton(label: l10n.commonSave, busy: busy, onPressed: _save),
        ],
      ),
    );
  }
}
