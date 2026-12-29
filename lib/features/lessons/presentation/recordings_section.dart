import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/failure_message.dart';
import '../../../core/files/course_file.dart';
import '../../../core/links/links.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/data/course_file_repository.dart';

/// The creator's own recordings of a lesson, to download. Never the video from
/// YouTube, which nobody may download.
class RecordingsSection extends StatelessWidget {
  const RecordingsSection({
    required this.files,
    required this.isArabic,
    super.key,
  });

  final List<CourseFile> files;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Spacing.sm,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.recordingsTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          Text(
            l10n.recordingsSource,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          ListGroup(
            children: [
              for (final file in files)
                RecordingTile(file: file, isArabic: isArabic),
            ],
          ),
        ],
      ),
    );
  }
}

class RecordingTile extends ConsumerStatefulWidget {
  const RecordingTile({required this.file, required this.isArabic, super.key});

  final CourseFile file;
  final bool isArabic;

  @override
  ConsumerState<RecordingTile> createState() => _RecordingTileState();
}

class _RecordingTileState extends ConsumerState<RecordingTile> {
  var _busy = false;

  Future<void> _open() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final address = await ref
          .read(courseFileRepositoryProvider)
          .downloadAddress(widget.file);
      if (mounted) await openLink(context, ref, address);
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(asFailure(error), l10n))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final file = widget.file;
    final isDrive = file.driveId != null;
    return ListTile(
      leading: Icon(
        isDrive
            ? Icons.add_to_drive
            : file.isAudio
            ? Icons.headphones_outlined
            : Icons.movie_outlined,
      ),
      title: CourseText(file.title, isArabic: widget.isArabic),
      subtitle: Text(isDrive ? l10n.fileOpenDrive : l10n.fileDownload),
      trailing: Icon(isDrive ? Icons.open_in_new : Icons.download_outlined),
      onTap: _busy ? null : _open,
    );
  }
}
