import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_status.dart';
import '../../auth/presentation/auth_controller.dart';

/// Guests see why an account is needed. The creator tools arrive in Phase 4.
class CreateScreen extends ConsumerWidget {
  const CreateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isRegistered = ref.watch(authControllerProvider) is Registered;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navCreate)),
      body: isRegistered
          ? MessageView(
              icon: Icons.construction_outlined,
              message: l10n.createPlaceholder,
            )
          : MessageView(
              icon: Icons.video_call_outlined,
              title: l10n.createGuestTitle,
              message: l10n.createGuestBody,
              actions: [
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
    );
  }
}
