import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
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
            BrandTitle(l10n.homeHeadline, child: _searchField(l10n)),
            // While a search or filter is on, results come right after it.
            if (!isFiltered) const _TrendingRow(),
            if (!isFiltered) const _ContinueBar(),
            _Filters(filter),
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

/// All, Arabic or English, and the time the learner has. The names of the
/// languages are never translated.
class _Filters extends ConsumerWidget {
  const _Filters(this.filter);

  final CourseFilter filter;

  Future<void> _chooseLength(BuildContext context, WidgetRef ref) async {
    final chosen = await showModalBottomSheet<({CourseLength? length})>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _LengthSheet(selected: filter.length),
    );
    if (chosen == null) return;
    ref.read(courseFilterProvider.notifier).showLength(chosen.length);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.md, Spacing.md, Spacing.md, 0),
      child: Wrap(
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
              onSelected: (_) => ref
                  .read(courseFilterProvider.notifier)
                  .showLanguage(isArabic: value),
            ),
          FilterChip(
            avatar: const Icon(Icons.timer_outlined),
            showCheckmark: false,
            label: Text(_lengthText(filter.length, l10n)),
            tooltip: l10n.filterTimeTitle,
            selected: filter.length != null,
            onSelected: (_) => _chooseLength(context, ref),
          ),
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

/// "How much time do you have?"
class _LengthSheet extends StatelessWidget {
  const _LengthSheet({required this.selected});

  final CourseLength? selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
              child: Semantics(
                header: true,
                child: Text(
                  l10n.filterTimeTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            const SizedBox(height: Spacing.sm),
            for (final length in [null, ...CourseLength.values])
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: Text(_lengthText(length, l10n)),
                selected: length == selected,
                trailing: length == selected ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, (length: length)),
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
        Text(
          l10n.courseBy(course.creatorNickname),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: Spacing.xs),
        Wrap(
          spacing: Spacing.xs,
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
                  Text(l10n.courseBy(course.creatorNickname), style: muted),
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
