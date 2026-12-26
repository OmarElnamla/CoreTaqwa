import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/tokens.dart';

/// A video's picture from YouTube, with the source named below it as
/// YouTube's branding rules require.
class VideoThumbnail extends StatelessWidget {
  const VideoThumbnail({required this.videoId, super.key});

  /// Null shows a neutral picture.
  final String? videoId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    final placeholder = ColoredBox(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Center(child: Icon(Icons.ondemand_video, color: color)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: Radii.md,
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: videoId == null
                ? placeholder
                : Image.network(
                    'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => placeholder,
                    loadingBuilder: (_, child, progress) =>
                        progress == null ? child : placeholder,
                  ),
          ),
        ),
        if (videoId != null) ...[
          const SizedBox(height: Spacing.xs),
          Text(
            AppLocalizations.of(context).videoSource,
            style: theme.textTheme.labelSmall?.copyWith(color: color),
          ),
        ],
      ],
    );
  }
}
