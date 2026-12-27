import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/form_page.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/auth_status.dart';
import '../domain/auth_validation.dart';
import 'auth_controller.dart';
import 'auth_dialogs.dart';
import 'auth_fields.dart';
import 'google_button.dart';

class LogInScreen extends ConsumerStatefulWidget {
  const LogInScreen({super.key});

  @override
  ConsumerState<LogInScreen> createState() => _LogInScreenState();
}

class _LogInScreenState extends ConsumerState<LogInScreen> with SubmitState {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _logIn() async {
    if (!_form.currentState!.validate()) return;
    final auth = ref.read(authControllerProvider.notifier);
    if (ref.read(authControllerProvider) is Guest) {
      final choice = await showTransferWarning(context);
      if (!mounted || choice == null) return;
      if (choice == GuestChoice.createAccount) {
        return context.go(Routes.profileSignUp);
      }
    }
    // On success the router leaves this screen by itself.
    await submit(
      () => auth.logIn(
        email: AuthValidation.normalizeEmail(_email.text),
        password: _password.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final path = GoRouterState.of(context).uri.path;
    return Form(
      key: _form,
      child: AutofillGroup(
        child: FormPage(
          title: l10n.authLogIn,
          children: [
            EmailField(controller: _email),
            PasswordField(controller: _password, onSubmitted: _logIn),
            if (failure case final failure?) FailureText(failure),
            BusyButton(label: l10n.authLogIn, busy: busy, onPressed: _logIn),
            TextButton(
              onPressed: busy
                  ? null
                  : () => context.go('$path/${Routes.forgotPassword}'),
              child: Text(l10n.authForgotPassword),
            ),
            const GoogleSection(),
          ],
        ),
      ),
    );
  }
}
