import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/failure_message.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/auth_validation.dart';

/// Turns a validation rule into the text a form field expects.
String? reasonText(BuildContext context, ValidationReason? reason) =>
    reason == null
    ? null
    : failureMessage(ValidationFailure(reason), AppLocalizations.of(context));

class EmailField extends StatelessWidget {
  const EmailField({required this.controller, this.onSubmitted, super.key});

  final TextEditingController controller;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    decoration: InputDecoration(
      labelText: AppLocalizations.of(context).authEmail,
      prefixIcon: const Icon(Icons.email_outlined),
    ),
    // Emails are always written left to right, also in Arabic.
    textDirection: TextDirection.ltr,
    keyboardType: TextInputType.emailAddress,
    autofillHints: const [AutofillHints.email],
    autocorrect: false,
    textInputAction: onSubmitted == null
        ? TextInputAction.next
        : TextInputAction.done,
    onFieldSubmitted: (_) => onSubmitted?.call(),
    validator: (value) =>
        reasonText(context, AuthValidation.email(value ?? '')),
  );
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    required this.controller,
    required this.onSubmitted,
    this.isNew = false,
    super.key,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;

  /// True when choosing a password, so the rules are shown and checked.
  final bool isNew;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      controller: widget.controller,
      decoration: InputDecoration(
        labelText: l10n.authPassword,
        helperText: widget.isNew ? l10n.authPasswordRules : null,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          onPressed: () => setState(() => _hidden = !_hidden),
          tooltip: _hidden ? l10n.authShowPassword : l10n.authHidePassword,
          icon: Icon(
            _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          ),
        ),
      ),
      textDirection: TextDirection.ltr,
      obscureText: _hidden,
      enableSuggestions: false,
      autocorrect: false,
      autofillHints: [
        widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
      ],
      textInputAction: TextInputAction.done,
      onFieldSubmitted: (_) => widget.onSubmitted(),
      validator: (value) => widget.isNew
          ? reasonText(context, AuthValidation.password(value ?? ''))
          : (value ?? '').isEmpty
          ? l10n.authPasswordRequired
          : null,
    );
  }
}

class CodeField extends StatelessWidget {
  const CodeField({
    required this.controller,
    required this.onSubmitted,
    super.key,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: l10n.authCode),
      style: Theme.of(context).textTheme.headlineSmall
          ?.copyWith(letterSpacing: Spacing.sm),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [_CodeFormatter()],
      onFieldSubmitted: (_) => onSubmitted(),
      validator: (value) => (value ?? '').length == AuthValidation.codeLength
          ? null
          : l10n.authCodeIncomplete,
    );
  }
}

/// Accepts Arabic digits and pasted text such as "123 456".
class _CodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var code = AuthValidation.normalizeCode(newValue.text);
    if (code.length > AuthValidation.codeLength) {
      code = code.substring(0, AuthValidation.codeLength);
    }
    return TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
  }
}

/// The required privacy note. Never says "completely anonymous".
class EmailHiddenNote extends StatelessWidget {
  const EmailHiddenNote({super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.visibility_off_outlined),
      const SizedBox(width: Spacing.sm),
      Expanded(child: Text(AppLocalizations.of(context).authEmailHidden)),
    ],
  );
}
