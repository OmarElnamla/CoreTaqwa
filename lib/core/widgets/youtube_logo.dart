import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../links/links.dart';

/// The official "Developed with YouTube" logo. YouTube asks apps that depend on
/// its videos to show it next to the player and to link it to YouTube.
///
/// The picture includes the required empty space and must not be changed,
/// recoloured or cropped. Never make it the most prominent thing on a page.
class YouTubeLogo extends ConsumerWidget {
  const YouTubeLogo({this.videoId, super.key});

  /// The video to open on YouTube. Null opens the YouTube home page.
  final String? videoId;

  /// At least 100 pixels on every phone sold today.
  static const _height = 64.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final address = switch (videoId) {
      final id? => Links.video(id),
      null => Links.youtube,
    };
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Semantics(
        link: true,
        label: AppLocalizations.of(context).youtubeLogoLabel,
        child: InkWell(
          onTap: () => openLink(context, ref, address),
          child: Image.asset(
            isDark
                ? 'assets/youtube/developed_with_youtube_on_dark.png'
                : 'assets/youtube/developed_with_youtube_on_light.png',
            height: _height,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }
}
