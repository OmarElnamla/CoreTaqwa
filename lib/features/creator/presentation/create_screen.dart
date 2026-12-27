import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_status.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../profile/presentation/nickname_controller.dart';
import '../domain/managed_course.dart';
import 'course_status_view.dart';
import 'creator_providers.dart';

/// The Create tab: the user's own courses, or what is needed to make one.
class CreateScreen extends ConsumerWidget {
  const CreateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (ref.watch(authControllerProvider) is! Registered) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.navCreate)),
        body: MessageView(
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

    final nickname = ref.watch(nicknameControllerProvider);
    final hasNickname = nickname.value != null;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.creatorMyCourses)),
      body: switch (nickname) {
        AsyncValue(hasValue: true) =>
          hasNickname
              ? const _OwnCourseList()
              : MessageView(
                  icon: Icons.badge_outlined,
                  message: l10n.creatorNeedsNickname,
                  actions: [
                    FilledButton(
                      onPressed: () => context.go(Routes.nickname),
                      child: Text(l10n.profileNoNickname),
                    ),
                  ],
                ),
        AsyncValue(hasError: true, isLoading: false) => ErrorView(
          error: nickname.error!,
          onRetry: () => ref.invalidate(nicknameControllerProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
      floatingActionButton: hasNickname
          ? FloatingActionButton.extended(
              onPressed: () => context.go(Routes.newCourse),
              icon: const Icon(Icons.add),
              label: Text(l10n.creatorNewCourse),
            )
          : null,
    );
  }
}

class _OwnCourseList extends ConsumerWidget {
  const _OwnCourseList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return PagedListView(
      value: ref.watch(ownCoursesProvider),
      onRefresh: () => ref.refresh(ownCoursesProvider.future),
      onLoadMore: () => ref.read(ownCoursesProvider.notifier).loadMore(),
      empty: MessageView(
        icon: Icons.video_call_outlined,
        message: l10n.creatorEmpty,
      ),
      itemBuilder: (course) => _OwnCourseCard(course: course),
    );
  }
}

class _OwnCourseCard extends StatelessWidget {
  const _OwnCourseCard({required this.course});

  final OwnCourse course;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => context.go(Routes.editCourse(course.id)),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Spacing.sm,
            children: [
              CourseText(
                course.title,
                isArabic: course.isArabic,
                style: theme.textTheme.titleMedium,
              ),
              CourseStatusLabel(status: course.status),
              if (course.status == CourseStatus.rejected)
                RejectionReason(reason: course.rejectionReason ?? ''),
            ],
          ),
        ),
      ),
    );
  }
}
