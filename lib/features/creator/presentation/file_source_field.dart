import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/failure_message.dart';
import '../../../core/files/course_file.dart';
import '../../../core/files/file_chooser.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/data/course_file_repository.dart';

/// Where a book or recording comes from: a file on the phone, or Google Drive.
class FileSource {
  final link = TextEditingController();
  bool isDrive = false;
  ChosenFile? file;

  /// The creator says that they may share the file.
  bool mayShare = false;

  /// Where [file] was uploaded, so that a second try does not send it again.
  String? _path;
  ChosenFile? _uploaded;

  bool get isEmpty => file == null && link.text.trim().isEmpty;

  /// Uploads the file, if needed, and returns the place of the source.
  Future<({String? driveId, String? path})> resolve(
    CourseFileRepository files,
    String courseId,
  ) async {
    if (isDrive) return (driveId: driveIdFromLink(link.text), path: null);
    if (_path == null || !identical(_uploaded, file)) {
      _path = await files.upload(courseId, file!);
      _uploaded = file;
    }
    return (driveId: null, path: _path);
  }

  void dispose() => link.dispose();
}

/// Lets the creator upload a file or paste a link from Google Drive, and asks
/// whether they may share it.
class FileSourceField extends ConsumerWidget {
  const FileSourceField({
    required this.source,
    required this.endings,
    required this.onChanged,
    this.enabled = true,
    this.onFile,
    super.key,
  });

  final FileSource source;

  /// The types that can be uploaded. Without any, the file must be on Google
  /// Drive.
  final List<String> endings;
  final VoidCallback onChanged;
  final bool enabled;

  /// Called with the chosen file, for example to suggest a title.
  final ValueChanged<ChosenFile>? onFile;

  Future<void> _choose(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    try {
      final file = await ref.read(fileChooserProvider)(endings);
      if (file == null || !context.mounted) return;
      source.file = file;
      onFile?.call(file);
      onChanged();
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(asFailure(error), l10n))),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.md,
      children: [
        if (endings.isNotEmpty)
          RadioGroup<bool>(
            groupValue: source.isDrive,
            onChanged: (value) {
              if (!enabled || value == null) return;
              source.isDrive = value;
              onChanged();
            },
            child: Column(
              children: [
                RadioListTile(
                  value: false,
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.fileFromPhone),
                  subtitle: Text(l10n.fileFromPhoneHelp),
                ),
                RadioListTile(
                  value: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.fileFromDrive),
                  subtitle: Text(l10n.fileFromDriveHelp),
                ),
              ],
            ),
          ),
        if (source.isDrive)
          TextFormField(
            controller: source.link,
            enabled: enabled,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: l10n.fileDriveLink,
              errorMaxLines: 3,
            ),
            keyboardType: TextInputType.url,
            autocorrect: false,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (value) => driveIdFromLink(value ?? '') == null
                ? l10n.fileDriveInvalid
                : null,
          )
        else
          FormField<ChosenFile>(
            validator: (_) => source.file == null ? l10n.fileMissing : null,
            builder: (field) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Spacing.xs,
              children: [
                OutlinedButton.icon(
                  onPressed: enabled ? () => _choose(context, ref) : null,
                  icon: const Icon(Icons.upload_file_outlined),
                  label: Text(source.file?.name ?? l10n.fileChoose),
                ),
                if (field.errorText case final error?)
                  Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        FormField<bool>(
          validator: (_) => source.mayShare ? null : l10n.fileRightsMissing,
          builder: (field) => CheckboxListTile(
            value: source.mayShare,
            enabled: enabled,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (value) {
              source.mayShare = value ?? false;
              onChanged();
            },
            title: Text(l10n.fileRights),
            subtitle: field.errorText == null
                ? null
                : Text(
                    field.errorText!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
