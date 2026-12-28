import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'certificate_providers.dart';

/// Every certificate the user has, also of courses that closed.
class CertificatesScreen extends ConsumerWidget {
  const CertificatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.certificatesTitle)),
      body: PagedListView(
        value: ref.watch(ownCertificatesProvider),
        onRefresh: () => ref.refresh(ownCertificatesProvider.future),
        onLoadMore: () => ref.read(ownCertificatesProvider.notifier).loadMore(),
        empty: MessageView(
          icon: Icons.workspace_premium_outlined,
          message: l10n.certificatesEmpty,
        ),
        itemBuilder: (certificate) => Card(
          child: ListTile(
            leading: const Icon(Icons.workspace_premium_outlined),
            title: CourseText(
              certificate.courseTitle,
              isArabic: certificate.isArabic,
            ),
            subtitle: Text(
              MaterialLocalizations.of(context)
                  .formatMediumDate(certificate.date.toLocal()),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                context.go(Routes.ownCertificate(certificate.courseId)),
          ),
        ),
      ),
    );
  }
}
