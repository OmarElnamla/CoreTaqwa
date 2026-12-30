import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/tokens.dart';
import '../l10n/generated/app_localizations.dart';

/// The four tabs. Each tab keeps its own state.
class AppShell extends StatelessWidget {
  const AppShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  // Subpages cover the tabs, so a tab always opens its own first page.
  // Restoring the last address could return to a page the user may no longer
  // open, such as login, and the router would send them to Home.
  void _open(int index) => shell.goBranch(index, initialLocation: true);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tabs = [
      (Icons.home_outlined, Icons.home, l10n.navHome),
      (Icons.menu_book_outlined, Icons.menu_book, l10n.navLearning),
      (Icons.add_circle_outline, Icons.add_circle, l10n.navCreate),
      (Icons.person_outline, Icons.person, l10n.navProfile),
    ];
    // At the side on a tablet or a phone held sideways, where height is short.
    if (Layout.isWide(context, MediaQuery.sizeOf(context).width)) {
      final isRtl = Directionality.of(context) == TextDirection.rtl;
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: _open,
              labelType: NavigationRailLabelType.all,
              scrollable: true,
              destinations: [
                for (final (icon, selectedIcon, label) in tabs)
                  NavigationRailDestination(
                    icon: Icon(icon),
                    selectedIcon: Icon(selectedIcon),
                    label: Text(label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                // The tabs already keep clear of the camera on their side.
                removeLeft: !isRtl,
                removeRight: isRtl,
                child: shell,
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: _open,
        destinations: [
          for (final (icon, selectedIcon, label) in tabs)
            NavigationDestination(
              icon: Icon(icon),
              selectedIcon: Icon(selectedIcon),
              label: label,
            ),
        ],
      ),
    );
  }
}
