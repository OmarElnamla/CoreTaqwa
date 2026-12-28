import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/domain/group_link.dart';

/// Asks for the link to a course's group. Null means cancel, and a null link
/// means that the group is removed.
Future<({String? link})?> showGroupLinkDialog(
  BuildContext context, {
  required String? current,
}) => showDialog(
  context: context,
  builder: (_) => _GroupLinkDialog(current: current),
);

class _GroupLinkDialog extends StatefulWidget {
  const _GroupLinkDialog({required this.current});

  final String? current;

  @override
  State<_GroupLinkDialog> createState() => _GroupLinkDialogState();
}

class _GroupLinkDialogState extends State<_GroupLinkDialog> {
  final _form = GlobalKey<FormState>();
  late final _link = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, (link: groupLinkFrom(_link.text)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.groupTitle),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.md,
          children: [
            Text(l10n.groupHelp),
            TextFormField(
              controller: _link,
              autofocus: true,
              autocorrect: false,
              keyboardType: TextInputType.url,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: l10n.groupField,
                errorMaxLines: 3,
              ),
              validator: (value) =>
                  groupLinkFrom(value ?? '') == null ? l10n.groupInvalid : null,
            ),
          ],
        ),
      ),
      actions: [
        if (widget.current != null)
          TextButton(
            onPressed: () => Navigator.pop(context, (link: null)),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(l10n.groupRemove),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        TextButton(onPressed: _save, child: Text(l10n.commonSave)),
      ],
    );
  }
}
