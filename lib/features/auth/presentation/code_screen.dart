import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/widgets/form_page.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/auth_status.dart';
import 'auth_controller.dart';
import 'auth_dialogs.dart';
import 'auth_fields.dart';

/// Checks the 6-digit code. On success the auth status changes and the router
/// opens the password screen.
class CodeScreen extends ConsumerStatefulWidget {
  const CodeScreen({required this.pending, super.key});

  final PendingCode pending;

  @override
  ConsumerState<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends ConsumerState<CodeScreen> with SubmitState {
  /// Supabase refuses a second email to the same user within 60 seconds.
  static const _resendDelay = 60;

  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  Timer? _timer;
  int _secondsLeft = _resendDelay;

  bool get _isReset => widget.pending.purpose == CodePurpose.resetPassword;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    _secondsLeft = _resendDelay;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _secondsLeft--);
      if (_secondsLeft == 0) timer.cancel();
    });
  }

  Future<void> _verify() async {
    if (!_form.currentState!.validate()) return;
    final auth = ref.read(authControllerProvider.notifier);
    // A reset opens an existing account, which replaces the guest session.
    if (_isReset && ref.read(authControllerProvider) is Guest) {
      final choice = await showTransferWarning(context);
      if (!mounted || choice == null) return;
      if (choice == GuestChoice.createAccount) {
        return context.go(Routes.profileSignUp);
      }
    }
    await submit(() => auth.verifyCode(widget.pending, _code.text));
    // Lets the user retype at once instead of deleting six digits.
    if (failure is ValidationFailure) _code.clear();
  }

  Future<void> _resend() async {
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).authCodeResent;
    final sent = await submit(
      () => ref
          .read(authControllerProvider.notifier)
          .sendCode(widget.pending.purpose, widget.pending.email),
    );
    if (!sent) return;
    _code.clear();
    setState(_startCountdown);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Form(
      key: _form,
      child: FormPage(
        title: l10n.authEnterCode,
        children: [
          Text(_isReset ? l10n.authResetCodeSentTo : l10n.authCodeSentTo),
          Text(
            widget.pending.email,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          CodeField(controller: _code, onSubmitted: _verify),
          if (failure case final failure?) FailureText(failure),
          BusyButton(label: l10n.authVerify, busy: busy, onPressed: _verify),
          TextButton(
            onPressed: busy || _secondsLeft > 0 ? null : _resend,
            child: Text(
              _secondsLeft > 0
                  ? l10n.authResendIn(_secondsLeft)
                  : l10n.authResend,
            ),
          ),
          TextButton(
            onPressed: busy ? null : () => context.pop(),
            child: Text(l10n.authChangeEmail),
          ),
        ],
      ),
    );
  }
}
