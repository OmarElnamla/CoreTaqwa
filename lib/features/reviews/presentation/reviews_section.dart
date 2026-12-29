import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/failure_message.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/account_badge.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/user_text.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_status.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../courses/domain/course.dart';
import '../../profile/presentation/nickname_controller.dart';
import '../data/review_repository.dart';
import '../domain/review.dart';
import 'review_providers.dart';

/// The reviews under a course, and the user's own.
class ReviewsSection extends ConsumerWidget {
  const ReviewsSection({
    required this.course,
    required this.location,
    super.key,
  });

  final Course course;

  /// The address of the course page.
  final String location;

  Future<void> _write(BuildContext context, CourseReview? mine) =>
      showDialog<void>(
        context: context,
        builder: (_) => _ReviewDialog(courseId: course.id, mine: mine),
      );

  Future<void> _report(
    BuildContext context,
    WidgetRef ref,
    CourseReview review,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.reviewReportTitle,
      body: l10n.reviewReportBody,
      confirm: l10n.reviewReport,
    );
    if (!confirmed) return;
    try {
      await ref
          .read(reviewRepositoryProvider)
          .report(course.id, review.authorId);
      messenger.showSnackBar(SnackBar(content: Text(l10n.reportSent)));
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(asFailure(error), l10n))),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final status = ref.watch(authControllerProvider);
    final userId = status.userId;
    final nickname = ref.watch(nicknameControllerProvider).value;
    final value = ref.watch(courseReviewsProvider(course.id));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [
        const SizedBox(height: Spacing.lg),
        Text(l10n.reviewsTitle, style: theme.textTheme.titleMedium),
        switch (value) {
          AsyncData(value: final reviews) => _Reviews(
            reviews: reviews,
            userId: userId,
            canWrite:
                status is Registered &&
                nickname != null &&
                userId != course.creatorId &&
                course.isStarted,
            isGuest: status is! Registered,
            onWrite: (mine) => _write(context, mine),
            onReport: (review) => _report(context, ref, review),
            onOpen: (review) =>
                context.go(Routes.person(location, review.authorId)),
          ),
          AsyncError(:final error) => Row(
            spacing: Spacing.sm,
            children: [
              Expanded(child: Text(failureMessage(asFailure(error), l10n))),
              TextButton(
                onPressed: () =>
                    ref.invalidate(courseReviewsProvider(course.id)),
                child: Text(l10n.commonRetry),
              ),
            ],
          ),
          _ => const Padding(
            padding: EdgeInsets.all(Spacing.md),
            child: Center(child: CircularProgressIndicator()),
          ),
        },
      ],
    );
  }
}

class _Reviews extends StatelessWidget {
  const _Reviews({
    required this.reviews,
    required this.userId,
    required this.canWrite,
    required this.isGuest,
    required this.onWrite,
    required this.onReport,
    required this.onOpen,
  });

  final CourseReviews reviews;
  final String? userId;
  final bool canWrite;
  final bool isGuest;
  final void Function(CourseReview? mine) onWrite;
  final void Function(CourseReview review) onReport;
  final void Function(CourseReview review) onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final mine = reviews.reviews
        .where((review) => review.authorId == userId)
        .firstOrNull;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [
        if (reviews.average case final average?)
          Row(
            spacing: Spacing.sm,
            children: [
              Stars(stars: average.round()),
              Flexible(
                child: Text(
                  l10n.reviewAverage(
                    NumberFormat('0.0', locale).format(average),
                    reviews.count,
                  ),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        if (canWrite)
          OutlinedButton.icon(
            onPressed: () => onWrite(mine),
            icon: const Icon(Icons.rate_review_outlined),
            label: Text(mine == null ? l10n.reviewWrite : l10n.reviewEdit),
          )
        else if (isGuest)
          Row(
            spacing: Spacing.sm,
            children: [
              Expanded(child: Text(l10n.reviewNeedsAccount)),
              TextButton(
                onPressed: () => context.go(Routes.profileSignUp),
                child: Text(l10n.authCreateAccount),
              ),
            ],
          ),
        if (reviews.reviews.isEmpty)
          Text(
            l10n.reviewsEmpty,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          for (final review in reviews.reviews)
            _ReviewTile(
              review: review,
              onOpen: () => onOpen(review),
              onReport: review.authorId == userId || userId == null
                  ? null
                  : () => onReport(review),
            ),
      ],
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({
    required this.review,
    required this.onOpen,
    required this.onReport,
  });

  final CourseReview review;
  final VoidCallback onOpen;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          Spacing.md,
          Spacing.sm,
          Spacing.xs,
          Spacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.xs,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: Spacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Semantics(
                        button: true,
                        label: l10n.personOpen(review.nickname),
                        excludeSemantics: true,
                        onTap: onOpen,
                        child: InkWell(
                          onTap: onOpen,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: 48,
                              minWidth: 48,
                            ),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              widthFactor: 1,
                              heightFactor: 1,
                              child: Text(
                                review.nickname,
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (review.badge case final badge?)
                        AccountBadgeTag(badge),
                      Stars(stars: review.stars),
                    ],
                  ),
                ),
                if (onReport case final onReport?)
                  PopupMenuButton<bool>(
                    tooltip: l10n.reviewOptions,
                    onSelected: (_) => onReport(),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: true,
                        child: Text(l10n.reviewReport),
                      ),
                    ],
                  )
                else
                  const SizedBox(height: 48),
              ],
            ),
            if (review.body.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: Spacing.sm),
                child: UserText(review.body),
              ),
          ],
        ),
      ),
    );
  }
}

/// 1 to 5 stars, read out as a number.
class Stars extends StatelessWidget {
  const Stars({required this.stars, super.key});

  final int stars;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.tertiary;
    return Semantics(
      label: AppLocalizations.of(context).reviewStars(stars),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= 5; i++)
              Icon(
                i <= stars ? Icons.star : Icons.star_border,
                size: 18,
                color: color,
              ),
          ],
        ),
      ),
    );
  }
}

class _ReviewDialog extends ConsumerStatefulWidget {
  const _ReviewDialog({required this.courseId, required this.mine});

  final String courseId;
  final CourseReview? mine;

  @override
  ConsumerState<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends ConsumerState<_ReviewDialog> with SubmitState {
  late int? _stars = widget.mine?.stars;
  late final _body = TextEditingController(text: widget.mine?.body);

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final stars = _stars;
    if (stars == null) return;
    final repository = ref.read(reviewRepositoryProvider);
    final saved = await submit(
      () => repository.save(widget.courseId, stars: stars, body: _body.text),
    );
    if (!saved || !mounted) return;
    ref.invalidate(courseReviewsProvider(widget.courseId));
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final repository = ref.read(reviewRepositoryProvider);
    final deleted = await submit(() => repository.deleteMine(widget.courseId));
    if (!deleted || !mounted) return;
    ref.invalidate(courseReviewsProvider(widget.courseId));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.mine == null ? l10n.reviewWrite : l10n.reviewEdit),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: Spacing.md,
        children: [
          Text(l10n.reviewStarsQuestion),
          Wrap(
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: l10n.reviewStars(i),
                  isSelected: _stars == i,
                  onPressed: busy ? null : () => setState(() => _stars = i),
                  icon: Icon(
                    i <= (_stars ?? 0) ? Icons.star : Icons.star_border,
                    color: theme.colorScheme.tertiary,
                  ),
                ),
            ],
          ),
          TextField(
            controller: _body,
            enabled: !busy,
            maxLength: CourseReview.maxBody,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: l10n.reviewBodyLabel,
              helperText: l10n.reviewBodyHelp,
              helperMaxLines: 3,
            ),
          ),
          if (failure case final failure?)
            Text(
              failureMessage(failure, l10n),
              style: TextStyle(color: theme.colorScheme.error),
            ),
        ],
      ),
      actions: [
        if (widget.mine != null)
          TextButton(
            onPressed: busy ? null : _delete,
            child: Text(l10n.commonDelete),
          ),
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: busy || _stars == null ? null : _save,
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
