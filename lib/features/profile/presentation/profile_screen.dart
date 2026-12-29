import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/failure_message.dart';
import '../../../core/pictures/picture_picker.dart';
import '../../../core/ranks/rank.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/brand_title.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/learning_path.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_status.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/auth_dialogs.dart';
import '../../auth/presentation/auth_fields.dart';
import '../../creator/domain/creator_application.dart';
import '../../creator/presentation/creator_providers.dart';
import '../../moderation/presentation/moderation_providers.dart';
import '../../settings/presentation/settings_controls.dart';
import '../data/profile_repository.dart';
import 'creator_card_provider.dart';
import 'nickname_controller.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen>
    with SubmitState {
  Future<void> _logOut() async {
    if (!await showLogOutConfirmation(context) || !mounted) return;
    await submit(ref.read(authControllerProvider.notifier).logOut);
  }

  Future<void> _leaveGuest() async {
    final choice = await showLeaveGuestWarning(context);
    if (!mounted) return;
    switch (choice) {
      case GuestChoice.createAccount:
        context.go(Routes.profileSignUp);
      case GuestChoice.proceed:
        await submit(ref.read(authControllerProvider.notifier).deleteAccount);
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(authControllerProvider);
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BrandTitle(
              l10n.navProfile,
              decoration: const LearningPath(),
              child: _Identity(
                email: status is Registered ? status.email : null,
                userId: status.userId,
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: Sizes.maxFormWidth),
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Spacing.md,
                    children: _sections(status),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _sections(AuthStatus status) {
    final l10n = AppLocalizations.of(context);
    return [
      if (status is Registered) ...[
        _NicknameCard(userId: status.userId),
        _RankCard(userId: status.userId),
      ] else
        const _GuestCard(),
      if (failure case final failure?) FailureText(failure),
      // The server refuses everyone else, even if they open these screens.
      if (ref.watch(isAdminProvider).value ?? false)
        _Group(
          title: l10n.profileAdmin,
          children: [
            _Link(
              icon: Icons.how_to_reg_outlined,
              label: l10n.applicationsTitle,
              route: Routes.applications,
            ),
            _Link(
              icon: Icons.rate_review_outlined,
              label: l10n.reviewQueue,
              route: Routes.reviewQueue,
            ),
            _Link(
              icon: Icons.flag_outlined,
              label: l10n.reportsTitle,
              route: Routes.reports,
            ),
          ],
        ),
      _Group(
        title: l10n.profileSettings,
        children: [
          _Setting(
            label: l10n.settingsLanguage,
            selector: const LanguageSelector(),
          ),
          _Setting(label: l10n.settingsTheme, selector: const ThemeSelector()),
        ],
      ),
      _Group(
        title: l10n.profileMore,
        children: [
          if (status is Registered)
            _Link(
              icon: Icons.workspace_premium_outlined,
              label: l10n.certificatesTitle,
              route: Routes.certificates,
            ),
          _Link(
            icon: Icons.help_outline,
            label: l10n.helpTitle,
            route: Routes.help,
          ),
          _Link(
            icon: Icons.person_off_outlined,
            label: l10n.blockedTitle,
            route: Routes.blocked,
          ),
          _Link(
            icon: Icons.privacy_tip_outlined,
            label: l10n.legalTitle,
            route: Routes.profileLegal,
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(
              status is Registered ? l10n.authLogOut : l10n.profileLeaveGuest,
            ),
            enabled: !busy,
            onTap: status is Registered ? _logOut : _leaveGuest,
          ),
          if (status is Registered)
            _Link(
              icon: Icons.delete_outline,
              label: l10n.deleteAccountTitle,
              route: Routes.deleteAccount,
              enabled: !busy,
            ),
        ],
      ),
    ];
  }
}

/// Who is using the app: a picture or letter, the nickname, and the own email.
class _Identity extends ConsumerWidget {
  const _Identity({required this.email, required this.userId});

  /// Null for a guest.
  final String? email;
  final String? userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final brand = BrandColors.of(context);
    final nickname = email == null
        ? null
        : ref.watch(nicknameControllerProvider).value;
    final name = email == null ? l10n.profileGuest : nickname;
    return Row(
      spacing: Spacing.md,
      children: [
        Avatar(
          name: nickname,
          picture: email == null || userId == null
              ? null
              : ref.watch(creatorCardProvider(userId!)).value?.picture,
          radius: 28,
          backgroundColor: brand.onHeader,
          foregroundColor: brand.header,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (name != null)
                Text(
                  name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: brand.onHeader,
                  ),
                ),
              if (email case final email?)
                Text(email, textDirection: TextDirection.ltr),
            ],
          ),
        ),
      ],
    );
  }
}

/// A titled card of rows.
class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Spacing.sm,
    children: [
      Semantics(
        header: true,
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      ),
      ListGroup(children: children),
    ],
  );
}

class _Link extends StatelessWidget {
  const _Link({
    required this.icon,
    required this.label,
    required this.route,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final String route;
  final bool enabled;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    trailing: const Icon(Icons.chevron_right),
    enabled: enabled,
    onTap: () => context.go(route),
  );
}

class _Setting extends StatelessWidget {
  const _Setting({required this.label, required this.selector});

  final String label;
  final Widget selector;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Spacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [Text(label), selector],
    ),
  );
}

class _GuestCard extends StatelessWidget {
  const _GuestCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: [
            Text(l10n.profileGuestBody),
            FilledButton(
              onPressed: () => context.go(Routes.profileSignUp),
              child: Text(l10n.authCreateAccount),
            ),
            OutlinedButton(
              onPressed: () => context.go(Routes.profileLogIn),
              child: Text(l10n.authLogIn),
            ),
          ],
        ),
      ),
    );
  }
}

enum _PictureAction { choose, remove }

/// Adds, changes or removes the user's own picture.
class _PictureTile extends ConsumerStatefulWidget {
  const _PictureTile({required this.userId});

  final String userId;

  @override
  ConsumerState<_PictureTile> createState() => _PictureTileState();
}

class _PictureTileState extends ConsumerState<_PictureTile> with SubmitState {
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
      } else if (await ref.read(avatarPickerProvider)() case final png?) {
        await repository.savePicture(png);
        changed = true;
      }
    });
    if (!done || !changed || !mounted) return;
    ref.invalidate(creatorCardProvider(widget.userId));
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
          leading: const Icon(Icons.photo_camera_outlined),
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

/// The user's own rank. Only for people who may make courses.
class _RankCard extends ConsumerWidget {
  const _RankCard({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminProvider).value ?? false;
    final isCreator =
        isAdmin ||
        ref.watch(myApplicationProvider).value?.status ==
            ApplicationStatus.approved;
    final count = ref.watch(creatorCardProvider(userId)).value?.learnerCount;
    if (!isCreator || count == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final rank = Rank.of(count);
    final next = Rank.after(count);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: [
            Row(
              spacing: Spacing.sm,
              children: [
                Icon(
                  isAdmin
                      ? Icons.admin_panel_settings_outlined
                      : Icons.workspace_premium_outlined,
                  color: theme.colorScheme.tertiary,
                ),
                Expanded(
                  child: Text(
                    isAdmin
                        ? l10n.profileIsAdmin
                        : l10n.rankTitle(rankText(rank, l10n)),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            // An admin is more than a new creator.
            if (isAdmin && rank.title != RankTitle.newCreator)
              Text(l10n.rankTitle(rankText(rank, l10n))),
            Text(l10n.learnerCount(count)),
            if (next != null) ...[
              // The texts around it say the same.
              ExcludeSemantics(
                child: LinearProgressIndicator(value: count / next.learners),
              ),
              Text(
                l10n.rankNext(
                  rankText(next, l10n),
                  l10n.learnerCount(next.learners),
                ),
              ),
            ],
            Text(
              l10n.rankNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NicknameCard extends ConsumerWidget {
  const _NicknameCard({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    void edit() => context.go(Routes.nickname);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: [
            switch (ref.watch(nicknameControllerProvider)) {
              AsyncData(value: _?) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.badge_outlined),
                title: Text(l10n.nicknameTitle),
                trailing: const Icon(Icons.edit_outlined),
                onTap: edit,
              ),
              AsyncData() => FilledButton.tonal(
                onPressed: edit,
                child: Text(l10n.profileNoNickname),
              ),
              AsyncError(:final error, isLoading: false) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(failureMessage(asFailure(error), l10n)),
                trailing: IconButton(
                  onPressed: () => ref.invalidate(nicknameControllerProvider),
                  tooltip: l10n.commonRetry,
                  icon: const Icon(Icons.refresh),
                ),
              ),
              _ => LinearProgressIndicator(semanticsLabel: l10n.commonLoading),
            },
            _PictureTile(userId: userId),
            const EmailHiddenNote(),
          ],
        ),
      ),
    );
  }
}
