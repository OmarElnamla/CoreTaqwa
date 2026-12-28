import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// A profile picture, or the first letter of the nickname without one.
/// Always stands next to the nickname, so screen readers skip it.
class Avatar extends StatelessWidget {
  const Avatar({
    required this.name,
    required this.picture,
    this.radius = 20,
    this.backgroundColor,
    this.foregroundColor,
    super.key,
  });

  /// Null or empty shows an icon.
  final String? name;
  final Uint8List? picture;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = foregroundColor ?? colors.onPrimaryContainer;
    final letter = name?.characters.firstOrNull?.toUpperCase();
    final fallback = letter == null
        ? Icon(Icons.person_outline, color: foreground)
        : Text(
            letter,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: foreground),
          );
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor ?? colors.primaryContainer,
        child: picture == null
            ? fallback
            : ClipOval(
                child: Image.memory(
                  picture!,
                  width: radius * 2,
                  height: radius * 2,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => Center(child: fallback),
                ),
              ),
      ),
    );
  }
}
