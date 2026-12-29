import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/brand_header.dart';
import '../../../core/widgets/brand_mark.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'auth_controller.dart';

/// Shown while the saved session is read.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final startup = ref.watch(startupProvider);
    if (startup case AsyncError(:final error)) {
      return Scaffold(
        body: SafeArea(
          child: ErrorView(
            error: error,
            onRetry: () => ref.invalidate(startupProvider),
          ),
        ),
      );
    }
    return Scaffold(
      body: SizedBox.expand(
        child: BrandBackground(
          hasPattern: true,
          child: SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: Spacing.lg,
              children: [
                const BrandMark(),
                CircularProgressIndicator(
                  color: BrandColors.of(context).onHeader,
                  semanticsLabel: AppLocalizations.of(context).commonLoading,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
