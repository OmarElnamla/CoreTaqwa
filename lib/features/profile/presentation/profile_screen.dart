import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/failure_message.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/brand_title.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_status.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/auth_dialogs.dart';
import '../../auth/presentation/auth_fields.dart';
import '../../moderation/presentation/moderation_providers.dart';
import '../../settings/presentation/settings_controls.dart';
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
              child: _Identity(
                email: status is Registered ? status.email : null,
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
      if (status is Registered) const _NicknameCard() else const _GuestCard(),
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

/// Who is using the app: a letter, the nickname, and the own email.
class _Identity extends ConsumerWidget {
  const _Identity({required this.email});

  /// Null for a guest.
  final String? email;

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
        ExcludeSemantics(
          child: CircleAvatar(
            radius: 28,
            backgroundColor: brand.onHeader,
            foregroundColor: brand.header,
            child: nickname == null
                ? const Icon(Icons.person_outline)
                : Text(
                    nickname.characters.first.toUpperCase(),
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: brand.header,
                    ),
                  ),
          ),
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

class _NicknameCard extends ConsumerWidget {
  const _NicknameCard();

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
            const EmailHiddenNote(),
          ],
        ),
      ),
    );
  }
}
