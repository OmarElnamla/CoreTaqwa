import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'auth_controller.dart';

/// Shown while the saved session is read.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: switch (ref.watch(startupProvider)) {
          AsyncError(:final error) => ErrorView(
            error: error,
            onRetry: () => ref.invalidate(startupProvider),
          ),
          _ => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.school_outlined,
                  size: Sizes.icon,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: Spacing.md),
                Text(l10n.appName, style: theme.textTheme.headlineMedium),
                const SizedBox(height: Spacing.lg),
                CircularProgressIndicator(semanticsLabel: l10n.commonLoading),
              ],
            ),
          ),
        },
      ),
    );
  }
}
