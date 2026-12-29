import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/brand_header.dart';
import '../../../core/widgets/brand_mark.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/auth_status.dart';
import 'auth_controller.dart';

/// Shown after logging out. A new guest is created only if the user asks.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with SubmitState {
  @override
  void initState() {
    super.initState();
    if (ref.read(authControllerProvider) case NoSession(expired: true)) {
      failure = const SessionExpiredFailure();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const BrandHeader(
              hasPattern: true,
              child: Center(child: BrandMark()),
            ),
            Expanded(
              child: MessageView(
                icon: Icons.waving_hand_outlined,
                title: l10n.welcomeTitle,
                message: l10n.welcomeBody,
                actions: [
                  if (failure case final failure?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Spacing.sm),
                      child: FailureText(failure),
                    ),
                  BusyButton(
                    label: l10n.authLogIn,
                    busy: false,
                    onPressed: () =>
                        busy ? null : context.go(Routes.welcomeLogIn),
                  ),
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => submit(
                            ref
                                .read(authControllerProvider.notifier)
                                .startGuest,
                          ),
                    child: Text(busy ? l10n.commonLoading : l10n.welcomeGuest),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
