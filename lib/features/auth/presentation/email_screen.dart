import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/widgets/form_page.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/auth_validation.dart';
import 'auth_controller.dart';
import 'auth_fields.dart';
import 'google_button.dart';

/// Asks for an email and sends a code, for a new account or a reset.
class EmailScreen extends ConsumerStatefulWidget {
  const EmailScreen({required this.purpose, super.key});

  final CodePurpose purpose;

  @override
  ConsumerState<EmailScreen> createState() => _EmailScreenState();
}

class _EmailScreenState extends ConsumerState<EmailScreen> with SubmitState {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (!_form.currentState!.validate()) return;
    final path = GoRouterState.of(context).uri.path;
    final sent = await submit(
      () => ref
          .read(authControllerProvider.notifier)
          .sendCode(widget.purpose, AuthValidation.normalizeEmail(_email.text)),
    );
    if (sent && mounted) context.go('$path/${Routes.code}');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isSignUp = widget.purpose == CodePurpose.signUp;
    final emailTaken = switch (failure) {
      ValidationFailure(reason: ValidationReason.emailTaken) => true,
      _ => false,
    };
    return Form(
      key: _form,
      child: FormPage(
        title: isSignUp ? l10n.authCreateAccount : l10n.authResetPassword,
        children: [
          Text(isSignUp ? l10n.authSignUpIntro : l10n.authResetIntro),
          EmailField(controller: _email, onSubmitted: _sendCode),
          if (isSignUp) const EmailHiddenNote(),
          if (failure case final failure?) FailureText(failure),
          BusyButton(
            label: l10n.authSendCode,
            busy: busy,
            onPressed: _sendCode,
          ),
          if (isSignUp && emailTaken)
            OutlinedButton(
              onPressed: () => context.go(Routes.profileLogIn),
              child: Text(l10n.authLogIn),
            ),
          if (isSignUp) const GoogleSection(),
        ],
      ),
    );
  }
}
