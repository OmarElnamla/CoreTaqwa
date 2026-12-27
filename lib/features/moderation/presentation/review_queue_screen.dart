import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'moderation_providers.dart';

/// Submitted courses, oldest first.
class ReviewQueueScreen extends ConsumerWidget {
  const ReviewQueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reviewQueue)),
      body: PagedListView(
        value: ref.watch(reviewQueueProvider),
        onRefresh: () => ref.refresh(reviewQueueProvider.future),
        onLoadMore: () => ref.read(reviewQueueProvider.notifier).loadMore(),
        empty: MessageView(
          icon: Icons.task_alt,
          message: l10n.reviewQueueEmpty,
        ),
        itemBuilder: (course) => Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            title: CourseText(course.title, isArabic: course.isArabic),
            subtitle: Text(l10n.courseBy(course.creatorNickname)),
            onTap: () =>
                context.go(Routes.review(Routes.reviewQueue, course.id)),
          ),
        ),
      ),
    );
  }
}
