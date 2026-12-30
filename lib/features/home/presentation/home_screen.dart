import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/account_badge.dart';
import '../../../core/widgets/brand_title.dart';
import '../../../core/widgets/closing_tag.dart';
import '../../../core/widgets/course_row.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/course_time.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/tag.dart';
import '../../../core/widgets/video_thumbnail.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/domain/course.dart';
import '../../courses/presentation/course_providers.dart';

/// Every open course, with a search and filters for language and time.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _typingPause = Duration(milliseconds: 400);

  /// The server reads no more than this.
  static const _maxQuery = 100;

  final _query = TextEditingController();
  Timer? _typing;

  /// What the list on screen was loaded for.
  CourseFilter? _shownFilter;

  @override
  void dispose() {
    _typing?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onTyped(String _) {
    _typing?.cancel();
    _typing = Timer(_typingPause, _search);
    setState(() {}); // Shows or hides the clear button.
  }

  void _search() {
    _typing?.cancel();
    ref.read(courseFilterProvider.notifier).search(_query.text);
  }

  void _clear() {
    setState(_query.clear);
    _search();
  }

  /// The old list stays while a search runs. It would be wrong after a search
  /// that failed, and an old "nothing found" would be wrong already.
  AsyncValue<PagedList<CourseSummary>> _listFor(
    CourseFilter filter,
    AsyncValue<PagedList<CourseSummary>> value,
  ) {
    if (value case AsyncValue(
      hasValue: true,
      hasError: false,
      isLoading: false,
    )) {
      _shownFilter = filter;
    }
    if (filter == _shownFilter || !value.hasValue) return value;
    if (value.isLoading) {
      return value.requireValue.items.isEmpty ? const AsyncLoading() : value;
    }
    return AsyncError(value.error!, value.stackTrace ?? StackTrace.empty);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final filter = ref.watch(courseFilterProvider);
    // Another user starts with an empty search.
    ref.listen(courseFilterProvider, (_, next) {
      if (next.query.isEmpty && _query.text.trim().isNotEmpty) {
        setState(_query.clear);
      }
    });
    final value = _listFor(filter, ref.watch(publishedCoursesProvider));
    final isFiltered =
        filter.query.isNotEmpty ||
        filter.isArabic != null ||
        filter.length != null;
    return Scaffold(
      body: PagedListView(
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BrandTitle(
              l10n.homeHeadline,
              child: Row(
                spacing: Spacing.sm,
                children: [
                  Expanded(child: _searchField(l10n)),
                  _FilterButton(filter),
                ],
              ),
            ),
            // While a search or filter is on, results come right after it.
            if (!isFiltered) const _TrendingRow(),
            if (!isFiltered) const _ContinueBar(),
            _ActiveFilters(filter),
            if (value.hasValue && value.isLoading && filter != _shownFilter)
              Padding(
                padding: const EdgeInsets.only(top: Spacing.sm),
                child: LinearProgressIndicator(
                  minHeight: Spacing.xs,
                  semanticsLabel: l10n.commonLoading,
                ),
              ),
            if (!isFiltered) _Heading(l10n.homeAllCourses),
          ],
        ),
        isDivided: true,
        value: value,
        onRefresh: () {
          ref
            ..invalidate(startedCoursesProvider)
            ..invalidate(trendingCoursesProvider);
          return ref.refresh(publishedCoursesProvider.future);
        },
        onLoadMore: () =>
            ref.read(publishedCoursesProvider.notifier).loadMore(),
        empty: isFiltered
            ? MessageView(icon: Icons.search_off, message: l10n.searchEmpty)
            : MessageView(
                icon: Icons.video_library_outlined,
                message: l10n.homeEmpty,
              ),
        itemBuilder: (course) => _CourseRow(course: course),
      ),
    );
  }

  Widget _searchField(AppLocalizations l10n) => TextField(
    controller: _query,
    onChanged: _onTyped,
    onSubmitted: (_) => _search(),
    // Or the keyboard opens again on the way back from a course.
    onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
    textInputAction: TextInputAction.search,
    inputFormatters: [LengthLimitingTextInputFormatter(_maxQuery)],
    decoration: InputDecoration(
      hintText: l10n.searchHint,
      prefixIcon: const Icon(Icons.search),
      suffixIcon: _query.text.isEmpty
          ? null
          : IconButton(
              onPressed: _clear,
              tooltip: l10n.searchClear,
              icon: const Icon(Icons.close),
            ),
    ),
  );
}

/// Opens the filters, and shows how many are on.
class _FilterButton extends StatelessWidget {
  const _FilterButton(this.filter);

  final CourseFilter filter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final count = [filter.isArabic, filter.length].nonNulls.length;
    // Quiet until a filter is on.
    return IconButton(
      style: IconButton.styleFrom(
        fixedSize: const Size.square(56),
        backgroundColor: count == 0
            ? colors.surfaceContainerLowest
            : colors.primary,
        foregroundColor: count == 0 ? colors.primary : colors.onPrimary,
        side: BorderSide(color: count == 0 ? colors.outline : colors.primary),
        shape: const RoundedRectangleBorder(borderRadius: Radii.md),
      ),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => const _FilterSheet(),
      ),
      tooltip: count == 0 ? l10n.filterTitle : l10n.filterCount(count),
      icon: ExcludeSemantics(
        child: Badge.count(
          count: count,
          isLabelVisible: count > 0,
          child: const Icon(Icons.tune),
        ),
      ),
    );
  }
}

/// The filters that are on. Each can be removed here.
class _ActiveFilters extends ConsumerWidget {
  const _ActiveFilters(this.filter);

  final CourseFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (filter.isArabic == null && filter.length == null) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(courseFilterProvider.notifier);
    Widget chip(String label, VoidCallback onRemove) => InputChip(
      label: Text(label),
      onDeleted: onRemove,
      deleteButtonTooltipMessage: l10n.filterRemove(label),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.md, Spacing.md, Spacing.md, 0),
      child: Wrap(
        spacing: Spacing.sm,
        runSpacing: Spacing.sm,
        children: [
          if (filter.isArabic case final isArabic?)
            chip(
              isArabic ? l10n.languageArabic : l10n.languageEnglish,
              () => controller.showLanguage(isArabic: null),
            ),
          if (filter.length case final length?)
            chip(_lengthText(length, l10n), () => controller.showLength(null)),
        ],
      ),
    );
  }
}

String _lengthText(CourseLength? length, AppLocalizations l10n) =>
    switch (length) {
      null => l10n.filterAnyTime,
      CourseLength.underOneHour => l10n.filterUnderOneHour,
      CourseLength.oneToThreeHours => l10n.filterOneToThreeHours,
      CourseLength.threeToTenHours => l10n.filterThreeToTenHours,
      CourseLength.overTenHours => l10n.filterOverTenHours,
    };

/// The language of the course and the time the learner has. A choice works at
/// once. The names of the languages are never translated.
class _FilterSheet extends ConsumerWidget {
  const _FilterSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final filter = ref.watch(courseFilterProvider);
    final controller = ref.read(courseFilterProvider.notifier);
    Widget heading(String text) => Semantics(
      header: true,
      child: Text(text, style: theme.textTheme.titleMedium),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.md,
          0,
          Spacing.md,
          Spacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: [
            Semantics(
              header: true,
              child: Text(l10n.filterTitle, style: theme.textTheme.titleLarge),
            ),
            const SizedBox(height: Spacing.xs),
            heading(l10n.filterLanguage),
            Wrap(
              spacing: Spacing.sm,
              runSpacing: Spacing.sm,
              children: [
                for (final (value, label) in [
                  (null, l10n.filterAll),
                  (true, l10n.languageArabic),
                  (false, l10n.languageEnglish),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: value == filter.isArabic,
                    onSelected: (_) => controller.showLanguage(isArabic: value),
                  ),
              ],
            ),
            const SizedBox(height: Spacing.sm),
            heading(l10n.filterTimeTitle),
            Wrap(
              spacing: Spacing.sm,
              runSpacing: Spacing.sm,
              children: [
                for (final length in [null, ...CourseLength.values])
                  ChoiceChip(
                    label: Text(_lengthText(length, l10n)),
                    selected: length == filter.length,
                    onSelected: (_) => controller.showLength(length),
                  ),
              ],
            ),
            const SizedBox(height: Spacing.md),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.filterShow),
            ),
            TextButton(
              onPressed: filter.isArabic == null && filter.length == null
                  ? null
                  : () => controller
                      ..showLanguage(isArabic: null)
                      ..showLength(null),
              child: Text(l10n.filterClear),
            ),
          ],
        ),
      ),
    );
  }
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({required this.course});

  final CourseSummary course;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return CourseRow(
      videoId: course.coverVideoId,
      onTap: () => context.go(Routes.course(Routes.home, course.id)),
      title: CourseText(
        course.title,
        isArabic: course.isArabic,
        style: theme.textTheme.titleMedium,
        maxLines: 2,
      ),
      details: [
        Wrap(
          spacing: Spacing.sm,
          runSpacing: Spacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              l10n.courseBy(course.creatorNickname),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (course.creatorBadge case final badge?) AccountBadgeTag(badge),
          ],
        ),
        Wrap(
          spacing: Spacing.md,
          runSpacing: Spacing.xs,
          children: [
            Tag(
              icon: Icons.translate,
              label: course.isArabic
                  ? l10n.languageArabic
                  : l10n.languageEnglish,
            ),
            if (course.lessonCount > 0 || course.quizCount == 0)
              Tag(
                icon: Icons.play_circle_outline,
                label: l10n.courseLessons(course.lessonCount),
              ),
            if (course.quizCount > 0)
              Tag(
                icon: Icons.quiz_outlined,
                label: l10n.courseQuizzes(course.quizCount),
              ),
            if (course.minutes case final minutes?)
              Tag(
                icon: Icons.timer_outlined,
                label: courseTimeText(minutes, l10n),
              ),
            if (course.opensAt case final opensAt?)
              OpeningTag(opensAt: opensAt)
            else if (course.closesAt case final closesAt?)
              ClosingTag(closesAt: closesAt),
          ],
        ),
      ],
    );
  }
}

/// The course the learner was busy with last, one tap away. Hidden while it is
/// unknown, so that it never delays or breaks Home.
class _ContinueBar extends ConsumerWidget {
  const _ContinueBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(startedCoursesProvider);
    if (value.hasError) return const SizedBox.shrink();
    final course = value.value
        ?.where(
          (course) =>
              course.title != null &&
              !course.isClosed &&
              course.opensAt == null &&
              course.completedCount < course.lessonCount,
        )
        .firstOrNull;
    if (course == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.md, Spacing.md, Spacing.md, 0),
      child: Material(
        color: colors.primary,
        borderRadius: Radii.md,
        child: InkWell(
          borderRadius: Radii.md,
          onTap: () => context.go(Routes.course(Routes.home, course.id)),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: Sizes.button.height),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.md,
                vertical: Spacing.sm,
              ),
              child: Row(
                spacing: Spacing.md,
                children: [
                  Icon(Icons.play_circle_fill, color: colors.onPrimary),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.commonContinue,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.onPrimary,
                          ),
                        ),
                        CourseText(
                          course.title!,
                          isArabic: course.isArabic,
                          maxLines: 1,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: colors.onPrimary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Courses many learners started lately (FR-57). Hidden while loading, on an
/// error and when there are none: the course list already reports problems.
class _TrendingRow extends ConsumerWidget {
  const _TrendingRow();

  static const _cardWidth = 272.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(trendingCoursesProvider).value ?? const [];
    if (courses.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    // Leaves part of the next card in view, also on narrow screens.
    final width = (MediaQuery.sizeOf(context).width - 2 * Spacing.xl).clamp(
      0.0,
      _cardWidth,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(l10n.homeTrending),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Spacing.sm,
            children: [
              for (final course in courses)
                SizedBox(
                  width: width,
                  child: _TrendingCard(course: course),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TrendingCard extends StatelessWidget {
  const _TrendingCard({required this.course});

  final CourseSummary course;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go(Routes.course(Routes.home, course.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VideoThumbnail(videoId: course.coverVideoId, isEdgeToEdge: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.md,
                Spacing.xs,
                Spacing.md,
                Spacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Spacing.xs,
                children: [
                  CourseText(
                    course.title,
                    isArabic: course.isArabic,
                    style: theme.textTheme.titleSmall,
                    maxLines: 2,
                  ),
                  Wrap(
                    spacing: Spacing.sm,
                    runSpacing: Spacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(l10n.courseBy(course.creatorNickname), style: muted),
                      if (course.creatorBadge case final badge?)
                        AccountBadgeTag(badge),
                    ],
                  ),
                  Text(l10n.courseLessons(course.lessonCount), style: muted),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small title above a part of Home.
class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      Spacing.md,
      Spacing.lg,
      Spacing.md,
      Spacing.xs,
    ),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}
