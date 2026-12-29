import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/widgets/paged_list.dart';
import '../../auth/domain/auth_status.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../courses/presentation/course_providers.dart';
import '../../creator/domain/creator_application.dart';
import '../../profile/presentation/creator_card_provider.dart';
import '../../profile/presentation/profile_providers.dart';
import '../data/moderation_repository.dart';
import '../domain/moderation.dart';

/// Decides which screens to show. The server checks every admin action again.
///
/// Nothing on screen says that this failed, so it tries again by itself.
final isAdminProvider = FutureProvider<bool>((ref) async {
  // Guests are never admins, so the server is not asked.
  if (ref.watch(authControllerProvider) is! Registered) return false;
  return ref.watch(moderationRepositoryProvider).isAdmin();
}, retry: (_, _) => const Duration(seconds: 10));

/// Whether the user's own courses go live without a review. Only decides what
/// to show, like [isAdminProvider].
final isTrustedProvider = FutureProvider<bool>((ref) async {
  if (ref.watch(authControllerProvider) is! Registered) return false;
  return ref.watch(moderationRepositoryProvider).isTrusted();
}, retry: (_, _) => const Duration(seconds: 10));

final trustedAccountsProvider =
    AsyncNotifierProvider.autoDispose<
      TrustedAccounts,
      PagedList<TrustedAccount>
    >(TrustedAccounts.new);

/// People whose courses go live without a review.
class TrustedAccounts extends PagedNotifier<TrustedAccount> {
  @override
  bool watchDependencies() => ref.watch(currentUserIdProvider) != null;

  @override
  Future<List<TrustedAccount>> fetchPage({
    required int offset,
    required int limit,
  }) => ref
      .read(moderationRepositoryProvider)
      .fetchTrusted(offset: offset, limit: limit);

  @override
  String idOf(TrustedAccount item) => item.id;

  Future<void> add(String nickname) =>
      _change((repository) => repository.trust(nickname));

  Future<void> remove(String userId) =>
      _change((repository) => repository.stopTrusting(userId));

  Future<void> _change(
    Future<void> Function(ModerationRepository repository) change,
  ) async {
    final link = ref.keepAlive();
    try {
      await change(ref.read(moderationRepositoryProvider));
      if (!ref.mounted) return;
      // Everything that shows the badge next to a name.
      ref
        ..invalidate(isTrustedProvider)
        ..invalidate(publicProfileProvider)
        ..invalidate(creatorCardProvider)
        ..invalidate(publishedCoursesProvider)
        ..invalidate(trendingCoursesProvider)
        ..invalidateSelf();
    } finally {
      link.close();
    }
  }
}

final creatorEmailProvider = FutureProvider.autoDispose.family<String?, String>(
  (ref, creatorId) =>
      ref.watch(moderationRepositoryProvider).fetchCreatorEmail(creatorId),
);

final blockedCreatorsProvider =
    AsyncNotifierProvider.autoDispose<
      BlockedCreators,
      PagedList<BlockedCreator>
    >(BlockedCreators.new);

class BlockedCreators extends PagedNotifier<BlockedCreator> {
  @override
  bool watchDependencies() => ref.watch(currentUserIdProvider) != null;

  @override
  Future<List<BlockedCreator>> fetchPage({
    required int offset,
    required int limit,
  }) => ref
      .read(moderationRepositoryProvider)
      .fetchBlocked(offset: offset, limit: limit);

  @override
  String idOf(BlockedCreator item) => item.id;

  Future<void> block(String creatorId) =>
      _change((repository) => repository.block(creatorId));

  Future<void> unblock(String creatorId) =>
      _change((repository) => repository.unblock(creatorId));

  Future<void> _change(
    Future<void> Function(ModerationRepository repository) change,
  ) async {
    final link = ref.keepAlive();
    try {
      await change(ref.read(moderationRepositoryProvider));
      if (!ref.mounted) return;
      ref
        ..invalidate(publishedCoursesProvider)
        ..invalidate(startedCoursesProvider)
        ..invalidateSelf();
    } finally {
      link.close();
    }
  }
}

final reviewQueueProvider =
    AsyncNotifierProvider.autoDispose<ReviewQueue, PagedList<PendingCourse>>(
      ReviewQueue.new,
    );

class ReviewQueue extends PagedNotifier<PendingCourse> {
  @override
  bool watchDependencies() => ref.watch(currentUserIdProvider) != null;

  @override
  Future<List<PendingCourse>> fetchPage({
    required int offset,
    required int limit,
  }) => ref
      .read(moderationRepositoryProvider)
      .fetchQueue(offset: offset, limit: limit);

  @override
  String idOf(PendingCourse item) => item.id;
}

final applicationsProvider =
    AsyncNotifierProvider.autoDispose<
      Applications,
      PagedList<PendingApplication>
    >(Applications.new);

/// People who want to make courses.
class Applications extends PagedNotifier<PendingApplication> {
  @override
  bool watchDependencies() => ref.watch(currentUserIdProvider) != null;

  @override
  Future<List<PendingApplication>> fetchPage({
    required int offset,
    required int limit,
  }) => ref
      .read(moderationRepositoryProvider)
      .fetchApplications(offset: offset, limit: limit);

  @override
  String idOf(PendingApplication item) => item.application.userId;

  /// Approves when [refusal] is null. An outdated
  /// application fails, and the list then shows its new version.
  Future<void> decide(CreatorApplication application, {String? refusal}) async {
    try {
      await ref
          .read(moderationRepositoryProvider)
          .decideApplication(application, refusal: refusal);
      if (ref.mounted) ref.invalidateSelf();
    } on ValidationFailure {
      if (ref.mounted) ref.invalidateSelf();
      rethrow;
    }
  }
}

final openReportsProvider =
    AsyncNotifierProvider.autoDispose<OpenReports, PagedList<Report>>(
      OpenReports.new,
    );

class OpenReports extends PagedNotifier<Report> {
  @override
  bool watchDependencies() => ref.watch(currentUserIdProvider) != null;

  @override
  Future<List<Report>> fetchPage({required int offset, required int limit}) =>
      ref
          .read(moderationRepositoryProvider)
          .fetchReports(offset: offset, limit: limit);

  @override
  String idOf(Report item) => item.id;

  Future<void> dismiss(String id) async {
    await ref.read(moderationRepositoryProvider).dismissReport(id);
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> removeReview(Report report) async {
    await ref
        .read(moderationRepositoryProvider)
        .removeReview(report.courseId!, report.reviewUserId!);
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> clearProfile(String userId) async {
    await ref.read(moderationRepositoryProvider).clearProfile(userId);
    if (ref.mounted) ref.invalidateSelf();
  }
}
