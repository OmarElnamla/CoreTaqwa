import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/brand_title.dart';
import '../../../core/widgets/closing_tag.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/tag.dart';
import '../../../core/widgets/video_thumbnail.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/domain/course.dart';
import '../../courses/presentation/course_providers.dart';

/// Every open course, with a search and a language filter.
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
    final isFiltered = filter.query.isNotEmpty || filter.isArabic != null;
    return Scaffold(
      body: PagedListView(
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BrandTitle(l10n.homeHeadline, child: _searchField(l10n)),
            _LanguageFilter(isArabic: filter.isArabic),
            if (value.hasValue && value.isLoading && filter != _shownFilter)
              LinearProgressIndicator(
                minHeight: Spacing.xs,
                semanticsLabel: l10n.commonLoading,
              ),
          ],
        ),
        value: value,
        onRefresh: () => ref.refresh(publishedCoursesProvider.future),
        onLoadMore: () =>
            ref.read(publishedCoursesProvider.notifier).loadMore(),
        empty: isFiltered
            ? MessageView(icon: Icons.search_off, message: l10n.searchEmpty)
            : MessageView(
                icon: Icons.video_library_outlined,
                message: l10n.homeEmpty,
              ),
        itemBuilder: (course) => _CourseCard(course: course),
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

/// All, Arabic or English. The names of the languages are never translated.
class _LanguageFilter extends ConsumerWidget {
  const _LanguageFilter({required this.isArabic});

  final bool? isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.md, Spacing.md, Spacing.md, 0),
      child: Wrap(
        spacing: Spacing.sm,
        children: [
          for (final (value, label) in [
            (null, l10n.filterAll),
            (true, l10n.languageArabic),
            (false, l10n.languageEnglish),
          ])
            ChoiceChip(
              label: Text(label),
              selected: value == isArabic,
              onSelected: (_) => ref
                  .read(courseFilterProvider.notifier)
                  .showLanguage(isArabic: value),
            ),
        ],
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course});

  final CourseSummary course;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: () => context.go(Routes.course(Routes.home, course.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VideoThumbnail(videoId: course.coverVideoId, isEdgeToEdge: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.md,
                Spacing.sm,
                Spacing.md,
                Spacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CourseText(
                    course.title,
                    isArabic: course.isArabic,
                    style: theme.textTheme.titleLarge,
                    maxLines: 2,
                  ),
                  const SizedBox(height: Spacing.xs),
                  Text(
                    l10n.courseBy(course.creatorNickname),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  Wrap(
                    spacing: Spacing.sm,
                    runSpacing: Spacing.sm,
                    children: [
                      Tag(
                        icon: Icons.translate,
                        tone: TagTone.primary,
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
                      if (course.closesAt case final closesAt?)
                        ClosingTag(closesAt: closesAt),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
