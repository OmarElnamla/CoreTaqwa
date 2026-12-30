import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/pictures/picture_picker.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/form_page.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/profile_repository.dart';
import 'creator_card_provider.dart';
import 'nickname_controller.dart';
import 'profile_providers.dart';

enum _PictureAction { choose, remove }

/// Adds, changes or removes the user's own picture.
class PictureTile extends ConsumerStatefulWidget {
  const PictureTile({required this.userId, super.key});

  final String userId;

  @override
  ConsumerState<PictureTile> createState() => _PictureTileState();
}

class _PictureTileState extends ConsumerState<PictureTile> with SubmitState {
  Future<void> _edit({required bool hasPicture}) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final action = hasPicture
        ? await showModalBottomSheet<_PictureAction>(
            context: context,
            showDragHandle: true,
            builder: (context) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.photo_library_outlined),
                    title: Text(l10n.pictureChoose),
                    onTap: () => Navigator.pop(context, _PictureAction.choose),
                  ),
                  ListTile(
                    leading: const Icon(Icons.delete_outline),
                    title: Text(l10n.pictureRemove),
                    onTap: () => Navigator.pop(context, _PictureAction.remove),
                  ),
                ],
              ),
            ),
          )
        : _PictureAction.choose;
    if (action == null || !mounted) return;
    var changed = false;
    final done = await submit(() async {
      final repository = ref.read(profileRepositoryProvider);
      if (action == _PictureAction.remove) {
        await repository.removePicture(widget.userId);
        changed = true;
      } else {
        final picked = await ref.read(avatarPickerProvider)();
        if (picked == null || !mounted) return;
        final crop = ref.read(pictureCropperProvider);
        final png = await crop(context, picked, CropShape.avatar);
        if (png == null) return;
        await repository.savePicture(png);
        changed = true;
      }
    });
    if (!done || !changed || !mounted) return;
    ref
      ..invalidate(creatorCardProvider(widget.userId))
      ..invalidate(publicProfileProvider(widget.userId));
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          action == _PictureAction.remove
              ? l10n.pictureRemoved
              : l10n.pictureSaved,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final card = ref.watch(creatorCardProvider(widget.userId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Avatar(
            name: ref.watch(nicknameControllerProvider).value,
            picture: card.value?.picture,
            radius: 24,
          ),
          title: Text(l10n.pictureTitle),
          subtitle: Text(l10n.pictureNote),
          trailing: busy
              ? SizedBox.square(
                  dimension: Spacing.lg,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: l10n.commonLoading,
                  ),
                )
              : const Icon(Icons.edit_outlined),
          onTap: busy
              ? null
              : () => _edit(hasPicture: card.value?.picture != null),
        ),
        if (failure case final failure?) FailureText(failure),
      ],
    );
  }
}
