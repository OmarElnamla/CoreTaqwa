import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/failure_message.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/form_page.dart';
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
    final titleStyle = Theme.of(context).textTheme.titleMedium;
    final status = ref.watch(authControllerProvider);
    return FormPage(
      title: l10n.navProfile,
      children: [
        if (status is Registered)
          _RegisteredCard(email: status.email)
        else
          const _GuestCard(),
        if (failure case final failure?) FailureText(failure),
        Text(l10n.settingsLanguage, style: titleStyle),
        const LanguageSelector(),
        Text(l10n.settingsTheme, style: titleStyle),
        const ThemeSelector(),
        const Divider(),
        // The server refuses everyone else, even if they open these screens.
        if (ref.watch(isAdminProvider).value ?? false) ...[
          ListTile(
            leading: const Icon(Icons.rate_review_outlined),
            title: Text(l10n.reviewQueue),
            onTap: () => context.go(Routes.reviewQueue),
          ),
          ListTile(
            leading: const Icon(Icons.flag_outlined),
            title: Text(l10n.reportsTitle),
            onTap: () => context.go(Routes.reports),
          ),
        ],
        ListTile(
          leading: const Icon(Icons.person_off_outlined),
          title: Text(l10n.blockedTitle),
          onTap: () => context.go(Routes.blocked),
        ),
        ListTile(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: Text(l10n.legalTitle),
          onTap: () => context.go(Routes.profileLegal),
        ),
        if (status is Registered) ...[
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(l10n.authLogOut),
            enabled: !busy,
            onTap: _logOut,
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.deleteAccountTitle),
            enabled: !busy,
            onTap: () => context.go(Routes.deleteAccount),
          ),
        ] else
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(l10n.profileLeaveGuest),
            enabled: !busy,
            onTap: _leaveGuest,
          ),
      ],
    );
  }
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
            Text(
              l10n.profileGuest,
              style: Theme.of(context).textTheme.titleLarge,
            ),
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

class _RegisteredCard extends ConsumerWidget {
  const _RegisteredCard({required this.email});

  final String email;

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
              AsyncData(value: final nickname?) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  nickname,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                subtitle: Text(l10n.nicknameTitle),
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
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(email, textDirection: TextDirection.ltr),
            ),
            const EmailHiddenNote(),
          ],
        ),
      ),
    );
  }
}
