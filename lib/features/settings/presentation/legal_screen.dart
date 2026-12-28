import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../app/routes.dart';
import '../../../core/links/links.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/youtube_logo.dart';
import '../../../l10n/generated/app_localizations.dart';

/// For example "1.0.0 (3)", marked as left to right inside Arabic text.
final appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return '\u2066${info.version} (${info.buildNumber})\u2069';
});

/// Everything about the app itself: policy, terms, YouTube, licenses, version.
class LegalScreen extends ConsumerWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final path = GoRouterState.of(context).uri.path;
    final version = ref.watch(appVersionProvider).value;
    return FormPage(
      title: l10n.legalTitle,
      children: [
        ListGroup(
          children: [
            ListTile(
              leading: const Icon(Icons.privacy_tip_outlined),
              title: Text(l10n.legalPrivacy),
              onTap: () => context.go('$path/${Routes.privacy}'),
            ),
            ListTile(
              leading: const Icon(Icons.gavel_outlined),
              title: Text(l10n.legalTerms),
              onTap: () => context.go('$path/${Routes.terms}'),
            ),
            ListTile(
              leading: const Icon(Icons.open_in_new),
              title: Text(l10n.legalYouTubeTerms),
              onTap: () => openLink(context, ref, Links.youtubeTerms),
            ),
            ListTile(
              leading: const Icon(Icons.open_in_new),
              title: Text(l10n.legalGooglePrivacy),
              onTap: () => openLink(context, ref, Links.googlePrivacy),
            ),
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(l10n.legalLicenses),
              onTap: () => showLicensePage(
                context: context,
                applicationName: l10n.appName,
                applicationVersion: version,
              ),
            ),
            if (version != null)
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(l10n.legalVersion),
                subtitle: Text(version),
              ),
          ],
        ),
        const YouTubeLogo(),
      ],
    );
  }
}
