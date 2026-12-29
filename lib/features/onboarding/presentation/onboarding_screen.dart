import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/brand_header.dart';
import '../../../core/widgets/brand_mark.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../settings/presentation/settings_controls.dart';

/// Language choice and two short pages. "Start" creates the guest session.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with SubmitState {
  static const _pageCount = 3;

  final _pages = PageController();
  int _page = 0;

  bool get _isLast => _page == _pageCount - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_isLast) {
      await submit(ref.read(authControllerProvider.notifier).startGuest);
    } else {
      await _pages.nextPage(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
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
              child: PageView(
                controller: _pages,
                onPageChanged: (page) => setState(() => _page = page),
                children: [
                  MessageView(
                    icon: Icons.translate,
                    message: l10n.onboardingLanguageTitle,
                    actions: const [LanguageSelector()],
                  ),
                  MessageView(
                    icon: Icons.play_circle_outline,
                    title: l10n.onboardingLearnTitle,
                    message: l10n.onboardingLearnBody,
                  ),
                  MessageView(
                    icon: Icons.person_outline,
                    title: l10n.onboardingGuestTitle,
                    message: l10n.onboardingGuestBody,
                  ),
                ],
              ),
            ),
            _PageDots(count: _pageCount, current: _page),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: Sizes.maxFormWidth),
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (failure case final failure?) ...[
                        FailureText(failure),
                        const SizedBox(height: Spacing.md),
                      ],
                      if (_isLast)
                        TextButton(
                          onPressed: () => context.go(Routes.onboardingLegal),
                          child: Text(
                            l10n.onboardingConsent,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      BusyButton(
                        label: _isLast ? l10n.onboardingStart : l10n.commonNext,
                        busy: busy,
                        onPressed: _continue,
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => context.go(Routes.onboardingLogIn),
                        child: Text(l10n.onboardingHaveAccount),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            Padding(
              padding: const EdgeInsets.all(Spacing.xs),
              child: CircleAvatar(
                radius: Spacing.xs,
                backgroundColor: i == current
                    ? colors.primary
                    : colors.outlineVariant,
              ),
            ),
        ],
      ),
    );
  }
}
