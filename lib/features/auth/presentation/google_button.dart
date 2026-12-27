import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/form_page.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/auth_status.dart';
import 'auth_controller.dart';
import 'auth_dialogs.dart';

/// "Continue with Google" below a form. Creates an account or logs in. A guest
/// keeps their progress when the Google account is new here.
///
/// Shows nothing when the app was built without a Google client ID.
class GoogleSection extends ConsumerStatefulWidget {
  const GoogleSection({super.key});

  @override
  ConsumerState<GoogleSection> createState() => _GoogleSectionState();
}

class _GoogleSectionState extends ConsumerState<GoogleSection>
    with SubmitState {
  Future<void> _continue() async {
    final auth = ref.read(authControllerProvider.notifier);
    // On success the router leaves this screen by itself.
    await submit(auth.continueWithGoogle);
    if (!mounted) return;
    if (failure case ValidationFailure(
      reason: ValidationReason.googleAccountTaken,
    )) {
      final choice = await showTransferWarning(context, canCreate: false);
      if (!mounted) return;
      if (choice != GuestChoice.proceed) return setState(() => failure = null);
      await submit(() => auth.continueWithGoogle(leaveGuest: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(authControllerProvider.notifier).hasGoogle) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final path = GoRouterState.of(context).uri.path;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.md,
      children: [
        Row(
          spacing: Spacing.md,
          children: [
            const Expanded(child: Divider()),
            Text(l10n.authOr),
            const Expanded(child: Divider()),
          ],
        ),
        if (failure case final failure?) FailureText(failure),
        GoogleButton(label: l10n.authGoogle, busy: busy, onPressed: _continue),
        // Someone who skipped the onboarding can create an account here.
        if (ref.watch(authControllerProvider) is NoSession)
          TextButton(
            onPressed: () => context.go(
              '${path.startsWith(Routes.onboarding) ? Routes.onboarding : Routes.welcome}/${Routes.legal}',
            ),
            child: Text(l10n.onboardingConsent, textAlign: TextAlign.center),
          ),
      ],
    );
  }
}

/// Google's own button colors and logo. Its branding rules do not allow others.
class GoogleButton extends StatelessWidget {
  const GoogleButton({
    required this.label,
    required this.busy,
    required this.onPressed,
    super.key,
  });

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? const Color(0xFFE3E3E3) : const Color(0xFF1F1F1F);
    return OutlinedButton(
      onPressed: busy ? null : onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: Sizes.button,
        backgroundColor: isDark ? const Color(0xFF131314) : Colors.white,
        foregroundColor: text,
        disabledForegroundColor: text,
        side: BorderSide(
          color: isDark ? const Color(0xFF8E918F) : const Color(0xFF747775),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 12,
        children: [
          SizedBox.square(
            dimension: 20,
            child: busy
                ? CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: AppLocalizations.of(context).commonLoading,
                  )
                : Image.asset(
                    isDark
                        ? 'assets/google/google_g_on_dark.png'
                        : 'assets/google/google_g_on_light.png',
                    excludeFromSemantics: true,
                  ),
          ),
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}
