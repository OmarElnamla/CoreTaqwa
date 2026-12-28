import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';

/// What a creator can do with a section or lesson. Null hides an entry.
class ItemMenu extends StatelessWidget {
  const ItemMenu({
    required this.enabled,
    required this.label,
    required this.onDelete,
    required this.onMoveUp,
    required this.onMoveDown,
    this.onRename,
    this.onMoveToSection,
    super.key,
  });

  final bool enabled;

  /// Read by screen readers, so that menus can be told apart.
  final String label;
  final VoidCallback? onRename;
  final VoidCallback onDelete;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onMoveToSection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<VoidCallback>(
      enabled: enabled,
      tooltip: label,
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (onRename case final action?)
          PopupMenuItem(value: action, child: Text(l10n.creatorRename)),
        if (onMoveUp case final action?)
          PopupMenuItem(value: action, child: Text(l10n.creatorMoveUp)),
        if (onMoveDown case final action?)
          PopupMenuItem(value: action, child: Text(l10n.creatorMoveDown)),
        if (onMoveToSection case final action?)
          PopupMenuItem(value: action, child: Text(l10n.planMoveTo)),
        PopupMenuItem(value: onDelete, child: Text(l10n.commonDelete)),
      ],
    );
  }
}

/// A copy of [items] with two of them exchanged.
List<T> swapped<T>(List<T> items, int a, int b) => [...items]
  ..[a] = items[b]
  ..[b] = items[a];
