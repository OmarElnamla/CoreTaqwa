import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../ranks/rank.dart';
import '../theme/tokens.dart';
import 'account_badge.dart';
import 'avatar.dart';
import 'tag.dart';

/// Who made a course: picture, nickname, rank and number of learners.
class CreatorLine extends StatelessWidget {
  const CreatorLine({
    required this.nickname,
    required this.picture,
    required this.learnerCount,
    required this.onTap,
    this.badge,
    super.key,
  });

  final String nickname;
  final Uint8List? picture;

  /// Null while it is unknown. Then there is no rank either.
  final int? learnerCount;

  final AccountBadge? badge;

  /// Opens the page of the creator.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            spacing: Spacing.sm,
            children: [
              Avatar(name: nickname, picture: picture),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Spacing.xs,
                  children: [
                    Wrap(
                      spacing: Spacing.sm,
                      runSpacing: Spacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          l10n.courseBy(nickname),
                          style: theme.textTheme.bodyLarge,
                        ),
                        if (badge case final badge?) AccountBadgeTag(badge),
                      ],
                    ),
                    if (learnerCount case final count?)
                      Wrap(
                        spacing: Spacing.sm,
                        runSpacing: Spacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Tag(
                            icon: Icons.workspace_premium_outlined,
                            tone: TagTone.time,
                            label: rankText(Rank.of(count), l10n),
                          ),
                          Text(
                            l10n.learnerCount(count),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
