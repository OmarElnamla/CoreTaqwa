import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/brand_title.dart';
import '../../../core/widgets/closing_tag.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_status.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../moderation/presentation/moderation_providers.dart';
import '../../profile/presentation/nickname_controller.dart';
import '../domain/creator_application.dart';
import '../domain/managed_course.dart';
import 'course_status_view.dart';
import 'creator_providers.dart';

/// The Create tab: the user's own courses, or what is needed to make one. That
/// is an account, then a nickname, then an approved application.
class CreateScreen extends ConsumerWidget {
  const CreateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (ref.watch(authControllerProvider) is! Registered) {
      return _Step(
        child: MessageView(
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
    if (!nickname.hasValue) {
      return _Step(
        child: _Waiting(
          value: nickname,
          onRetry: () => ref.invalidate(nicknameControllerProvider),
        ),
      );
    }
    if (nickname.value == null) {
      return _Step(
        child: MessageView(
          icon: Icons.badge_outlined,
          message: l10n.creatorNeedsNickname,
          actions: [
            FilledButton(
              onPressed: () => context.go(Routes.nickname),
              child: Text(l10n.profileNoNickname),
            ),
          ],
        ),
      );
    }

    // Admins and trusted accounts need no application. This only decides what to show: the server
    // checks both again.
    final isAdmin = ref.watch(isAdminProvider);
    final application = ref.watch(myApplicationProvider);
    final isTrusted = ref.watch(isTrustedProvider);
    if ((isAdmin.value ?? false) || (isTrusted.value ?? false)) {
      return const _OwnCourseList();
    }
    if (!application.hasValue ||
        (isAdmin.isLoading && !isAdmin.hasError) ||
        (isTrusted.isLoading && !isTrusted.hasError)) {
      return _Step(
        child: _Waiting(
          value: application,
          onRetry: () => ref.invalidate(myApplicationProvider),
        ),
      );
    }
    return application.value?.status == ApplicationStatus.approved
        ? const _OwnCourseList()
        : _Step(child: _ApplicationView(application: application.value));
  }
}

/// A page that explains what is missing.
class _Step extends StatelessWidget {
  const _Step({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrandTitle(AppLocalizations.of(context).navCreate),
        Expanded(child: child),
      ],
    ),
  );
}

class _Waiting extends StatelessWidget {
  const _Waiting({required this.value, required this.onRetry});

  final AsyncValue<Object?> value;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => value.hasError && !value.isLoading
      ? ErrorView(error: value.error!, onRetry: onRetry)
      : const Center(child: CircularProgressIndicator());
}

/// The way to become a creator: apply, wait, and perhaps apply again.
class _ApplicationView extends ConsumerWidget {
  const _ApplicationView({required this.application});

  final CreatorApplication? application;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    void apply() => context.go(Routes.apply);
    return switch (application) {
      null => MessageView(
        icon: Icons.school_outlined,
        title: l10n.applyTitle,
        message: l10n.applyBody,
        actions: [FilledButton(onPressed: apply, child: Text(l10n.applyStart))],
      ),
      CreatorApplication(
        status: ApplicationStatus.rejected,
        :final rejectionReason,
      ) =>
        MessageView(
          icon: Icons.feedback_outlined,
          title: l10n.applyRefusedTitle,
          message: l10n.creatorRejectionReason(rejectionReason ?? ''),
          actions: [
            FilledButton(onPressed: apply, child: Text(l10n.applyAgain)),
          ],
        ),
      _ => MessageView(
        icon: Icons.hourglass_empty,
        title: l10n.applyWaitingTitle,
        message: l10n.applyWaitingBody,
        actions: [
          OutlinedButton(
            onPressed: () => ref.invalidate(myApplicationProvider),
            child: Text(l10n.applyCheck),
          ),
        ],
      ),
    };
  }
}

class _OwnCourseList extends ConsumerWidget {
  const _OwnCourseList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: PagedListView(
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [BrandTitle(l10n.creatorMyCourses), const _MarkingTile()],
        ),
        value: ref.watch(ownCoursesProvider),
        onRefresh: () {
          ref.invalidate(attemptsToMarkProvider);
          return ref.refresh(ownCoursesProvider.future);
        },
        onLoadMore: () => ref.read(ownCoursesProvider.notifier).loadMore(),
        empty: MessageView(
          icon: Icons.video_call_outlined,
          message: l10n.creatorEmpty,
        ),
        itemBuilder: (course) => _OwnCourseCard(course: course),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go(Routes.newCourse),
        icon: const Icon(Icons.add),
        label: Text(l10n.creatorNewCourse),
      ),
    );
  }
}

/// The way to typed answers that wait. Hidden when there are none.
class _MarkingTile extends ConsumerWidget {
  const _MarkingTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final waiting = ref.watch(attemptsToMarkProvider).value;
    if (waiting == null || waiting.items.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.md, Spacing.md, Spacing.md, 0),
      child: ListGroup(
        children: [
          ListTile(
            leading: const Icon(Icons.rate_review_outlined),
            title: Text(l10n.markingTitle),
            subtitle: Text(
              waiting.hasMore
                  ? l10n.markingMany
                  : l10n.markingCount(waiting.items.length),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go(Routes.marking),
          ),
        ],
      ),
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
              Wrap(
                spacing: Spacing.sm,
                runSpacing: Spacing.sm,
                children: [
                  CourseStatusLabel(
                    status: course.status,
                    isClosed: course.isClosed,
                  ),
                  if (course.isUpcoming)
                    OpeningTag(opensAt: course.opensAt!)
                  else if (course.closesAt case final closesAt?
                      when course.status == CourseStatus.published &&
                          !course.isClosed)
                    ClosingTag(closesAt: closesAt),
                ],
              ),
              if (course.status == CourseStatus.rejected)
                RejectionReason(reason: course.rejectionReason ?? ''),
            ],
          ),
        ),
      ),
    );
  }
}
