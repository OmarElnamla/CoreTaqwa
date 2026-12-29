import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/failure_message.dart';
import '../../../core/links/links.dart';
import '../../../core/ranks/rank.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/account_badge.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/course_row.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/tag.dart';
import '../../../core/widgets/user_text.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../moderation/presentation/moderation_providers.dart';
import '../data/profile_repository.dart';
import '../domain/profile.dart';
import 'profile_providers.dart';

/// What everyone sees about a person: picture, bio, link and courses.
class PersonScreen extends ConsumerWidget {
  const PersonScreen({required this.userId, required this.location, super.key});

  final String userId;

  /// The address of this page.
  final String location;

  Future<void> _report(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.personReport,
      body: l10n.personReportBody,
      confirm: l10n.reportSend,
    );
    if (!confirmed) return;
    try {
      await ref.read(profileRepositoryProvider).reportProfile(userId);
      messenger.showSnackBar(SnackBar(content: Text(l10n.reportSent)));
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(asFailure(error), l10n))),
      );
    }
  }

  Future<void> _setTrusted(
    BuildContext context,
    WidgetRef ref,
    PublicProfile profile,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final trust = profile.badge != AccountBadge.trusted;
    final name = profile.nickname;
    final confirmed = await showConfirmation(
      context,
      title: trust
          ? l10n.trustedGiveTitle(name)
          : l10n.trustedRemoveTitle(name),
      body: trust ? l10n.trustedHelp : l10n.trustedRemoveBody,
      confirm: trust ? l10n.trustedGive : l10n.trustedRemove,
    );
    if (!confirmed || !context.mounted) return;
    final accounts = ref.read(trustedAccountsProvider.notifier);
    String message;
    try {
      await (trust ? accounts.add(name) : accounts.remove(userId));
      message = trust ? l10n.trustedAdded(name) : l10n.trustedRemoved(name);
    } catch (error) {
      message = failureMessage(asFailure(error), l10n);
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(publicProfileProvider(userId));
    // An admin needs no trust from others.
    final canTrust =
        (ref.watch(isAdminProvider).value ?? false) &&
        value.value?.badge != AccountBadge.admin;
    final isOwn = ref.watch(currentUserIdProvider) == userId;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.personTitle),
        actions: [
          if (value.value case final profile? when !isOwn)
            PopupMenuButton<VoidCallback>(
              tooltip: l10n.personOptions,
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                if (canTrust)
                  PopupMenuItem(
                    value: () => _setTrusted(context, ref, profile),
                    child: Text(
                      profile.badge == AccountBadge.trusted
                          ? l10n.trustedRemove
                          : l10n.trustedGive,
                    ),
                  ),
                PopupMenuItem(
                  value: () => _report(context, ref),
                  child: Text(l10n.personReport),
                ),
              ],
            ),
        ],
      ),
      body: switch (value) {
        AsyncData(value: final profile?) => RefreshIndicator(
          onRefresh: () {
            ref.invalidate(personCoursesProvider(profile.nickname));
            return ref.refresh(publicProfileProvider(userId).future);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: Sizes.maxFormWidth),
                child: _Person(
                  profile: profile,
                  isOwn: isOwn,
                  tab: location.startsWith(Routes.learning)
                      ? Routes.learning
                      : Routes.home,
                ),
              ),
            ),
          ),
        ),
        AsyncData() => MessageView(
          icon: Icons.person_off_outlined,
          message: l10n.personUnavailable,
        ),
        AsyncError(:final error, isLoading: false) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(publicProfileProvider(userId)),
        ),
        _ => Center(
          child: CircularProgressIndicator(semanticsLabel: l10n.commonLoading),
        ),
      },
    );
  }
}

class _Person extends ConsumerWidget {
  const _Person({
    required this.profile,
    required this.isOwn,
    required this.tab,
  });

  final PublicProfile profile;
  final bool isOwn;

  /// Where the courses open.
  final String tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Spacing.md,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
            child: Column(
              spacing: Spacing.sm,
              children: [
                Avatar(
                  name: profile.nickname,
                  picture: profile.picture,
                  radius: 44,
                ),
                Semantics(
                  header: true,
                  child: Text(
                    profile.nickname,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                if (profile.badge case final badge?) AccountBadgeTag(badge),
                if (profile.isCreator) ...[
                  Tag(
                    icon: Icons.workspace_premium_outlined,
                    tone: TagTone.time,
                    label: rankText(Rank.of(profile.learnerCount), l10n),
                  ),
                  Text(l10n.learnerCount(profile.learnerCount), style: muted),
                ],
                if (profile.bio.isEmpty)
                  Text(l10n.personNoBio, style: muted)
                else
                  SizedBox(
                    width: double.infinity,
                    child: UserText(profile.bio),
                  ),
                if (isOwn)
                  OutlinedButton.icon(
                    onPressed: () => context.go(Routes.editAccount),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(l10n.accountEdit),
                  ),
              ],
            ),
          ),
          if (profile.link != null || profile.email != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
              child: ListGroup(
                children: [
                  if (profile.link case final link?)
                    ListTile(
                      leading: const Icon(Icons.link),
                      title: Text(
                        link.substring('https://'.length),
                        textDirection: TextDirection.ltr,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => openLink(context, ref, Uri.parse(link)),
                    ),
                  if (profile.email case final email?)
                    ListTile(
                      leading: const Icon(Icons.mail_outline),
                      title: Text(email, textDirection: TextDirection.ltr),
                      onTap: () => openLink(
                        context,
                        ref,
                        Uri(scheme: 'mailto', path: email),
                      ),
                    ),
                ],
              ),
            ),
          if (profile.isCreator) _Courses(nickname: profile.nickname, tab: tab),
        ],
      ),
    );
  }
}

class _Courses extends ConsumerWidget {
  const _Courses({required this.nickname, required this.tab});

  final String nickname;
  final String tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
          child: Semantics(
            header: true,
            child: Text(l10n.personCourses, style: theme.textTheme.titleMedium),
          ),
        ),
        ...switch (ref.watch(personCoursesProvider(nickname))) {
          AsyncData(value: []) => [
            Padding(
              padding: const EdgeInsets.all(Spacing.md),
              child: Text(l10n.personNoCourses),
            ),
          ],
          AsyncData(value: final courses) => [
            for (final course in courses)
              CourseRow(
                videoId: course.coverVideoId,
                onTap: () => context.go(Routes.course(tab, course.id)),
                title: CourseText(
                  course.title,
                  isArabic: course.isArabic,
                  style: theme.textTheme.titleMedium,
                  maxLines: 2,
                ),
                details: [
                  Text(
                    l10n.courseLessons(course.lessonCount),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
          ],
          AsyncError(:final error, isLoading: false) => [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
              child: FailureText(asFailure(error)),
            ),
            TextButton(
              onPressed: () => ref.invalidate(personCoursesProvider(nickname)),
              child: Text(l10n.commonRetry),
            ),
          ],
          _ => [
            const Padding(
              padding: EdgeInsets.all(Spacing.md),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
        },
      ],
    );
  }
}
