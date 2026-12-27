import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/tokens.dart';
import 'text_limit.dart';

/// Asks before an action that is hard to undo. Returns true to go on.
Future<bool> showConfirmation(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
  bool isDestructive = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      scrollable: true,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(AppLocalizations.of(context).commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: isDestructive
              ? TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                )
              : null,
          child: Text(confirm),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Asks for a short text that must not be blank. Null means cancel.
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  required String label,
  required String confirm,
  required int maxLength,
  String initial = '',
  int maxLines = 1,
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextPrompt(
    title: title,
    label: label,
    confirm: confirm,
    maxLength: maxLength,
    initial: initial,
    maxLines: maxLines,
  ),
);

class _TextPrompt extends StatefulWidget {
  const _TextPrompt({
    required this.title,
    required this.label,
    required this.confirm,
    required this.maxLength,
    required this.initial,
    required this.maxLines,
  });

  final String title;
  final String label;
  final String confirm;
  final int maxLength;
  final String initial;
  final int maxLines;

  @override
  State<_TextPrompt> createState() => _TextPromptState();
}

class _TextPromptState extends State<_TextPrompt> {
  final _form = GlobalKey<FormState>();
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _confirm() {
    if (_form.currentState!.validate()) Navigator.pop(context, _text.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: Form(
        key: _form,
        child: Padding(
          padding: const EdgeInsets.only(top: Spacing.sm),
          child: TextFormField(
            controller: _text,
            autofocus: true,
            maxLength: widget.maxLength,
            inputFormatters: [TextLimit(widget.maxLength)],
            buildCounter: textLimitCounter(_text, widget.maxLength),
            minLines: 1,
            maxLines: widget.maxLines,
            decoration: InputDecoration(labelText: widget.label),
            validator: (value) => requiredText(value, l10n),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        TextButton(onPressed: _confirm, child: Text(widget.confirm)),
      ],
    );
  }
}

String? requiredText(String? value, AppLocalizations l10n) =>
    (value ?? '').trim().isEmpty ? l10n.commonRequired : null;

/// Asks before Back throws away what was typed.
class UnsavedGuard extends StatelessWidget {
  const UnsavedGuard({required this.isDirty, required this.child, super.key});

  final bool isDirty;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !isDirty,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final l10n = AppLocalizations.of(context);
      final leave = await showConfirmation(
        context,
        title: l10n.unsavedTitle,
        body: l10n.unsavedBody,
        confirm: l10n.unsavedDiscard,
        isDestructive: true,
      );
      if (leave && context.mounted) Navigator.pop(context);
    },
    child: child,
  );
}
