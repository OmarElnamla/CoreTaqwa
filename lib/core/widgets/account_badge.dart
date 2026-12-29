import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import 'tag.dart';

/// What everyone may know about an account. The server decides it.
enum AccountBadge {
  admin,
  trusted;

  static AccountBadge? fromCode(Object? code) => values.asNameMap()[code];
}

/// The word and symbol next to the name of an admin or a trusted account.
class AccountBadgeTag extends StatelessWidget {
  const AccountBadgeTag(this.badge, {super.key});

  final AccountBadge badge;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (badge) {
      AccountBadge.admin => Tag(
        icon: Icons.shield_outlined,
        tone: TagTone.primary,
        label: l10n.badgeAdmin,
      ),
      AccountBadge.trusted => Tag(
        icon: Icons.verified_outlined,
        tone: TagTone.primary,
        label: l10n.badgeTrusted,
      ),
    };
  }
}
