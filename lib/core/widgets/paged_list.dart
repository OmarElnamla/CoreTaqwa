import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../errors/app_failure.dart';
import '../errors/failure_message.dart';
import 'state_views.dart';

/// The part of a list loaded so far.
class PagedList<T> {
  const PagedList({
    this.items = const [],
    this.hasMore = false,
    this.moreFailure,
  });

  final List<T> items;
  final bool hasMore;

  /// Why the next page could not be loaded, if it failed.
  final AppFailure? moreFailure;
}

/// Loads a list page by page.
abstract class PagedNotifier<T> extends AsyncNotifier<PagedList<T>> {
  static const pageSize = 20;

  // Rows read so far. Differs from the list length when a row came twice.
  var _offset = 0;
  // The page request that is running. A refresh replaces it with null.
  Object? _request;

  /// Reads one page. Called for the first page inside [build], so it must not
  /// watch providers. Do that in [watchDependencies].
  Future<List<T>> fetchPage({required int offset, required int limit});

  /// Identifies an item, so that a row that moved is not shown twice.
  String idOf(T item);

  /// Watches what the list depends on. Returns false when it must stay empty.
  bool watchDependencies();

  @override
  Future<PagedList<T>> build() async {
    _offset = 0;
    _request = null;
    if (!watchDependencies()) return PagedList<T>();
    final page = await fetchPage(offset: 0, limit: pageSize);
    _offset = page.length;
    return PagedList(items: page, hasMore: page.length == pageSize);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (_request != null || current == null || !current.hasMore) return;
    final request = _request = Object();
    if (current.moreFailure != null) {
      state = AsyncData(PagedList(items: current.items, hasMore: true));
    }
    try {
      final page = await fetchPage(offset: _offset, limit: pageSize);
      // A refresh may have replaced the list while this page was loading.
      if (!ref.mounted || !identical(_request, request)) return;
      _offset += page.length;
      // A new row at the top pushes the others down, so one can repeat.
      final known = {for (final item in current.items) idOf(item)};
      state = AsyncData(
        PagedList(
          items: [
            ...current.items,
            ...page.where((item) => !known.contains(idOf(item))),
          ],
          hasMore: page.length == pageSize,
        ),
      );
    } on AppFailure catch (failure) {
      if (!ref.mounted || !identical(_request, request)) return;
      state = AsyncData(
        PagedList(items: current.items, hasMore: true, moreFailure: failure),
      );
    } finally {
      if (identical(_request, request)) _request = null;
    }
  }
}

/// Shows a [PagedList] with pull to refresh and all its states.
class PagedListView<T> extends StatelessWidget {
  const PagedListView({
    required this.value,
    required this.onRefresh,
    required this.onLoadMore,
    required this.empty,
    required this.itemBuilder,
    this.header,
    this.isDivided = false,
    super.key,
  });

  /// Scrolls with the list and stays in every state.
  final Widget? header;
  final bool isDivided;

  final AsyncValue<PagedList<T>> value;
  final Future<Object?> Function() onRefresh;
  final VoidCallback onLoadMore;
  final Widget empty;
  final Widget Function(T item) itemBuilder;

  @override
  Widget build(BuildContext context) => RefreshableList(
    header: header,
    isDivided: isDivided,
    value: value,
    onRefresh: onRefresh,
    isEmpty: (list) => list.items.isEmpty && !list.hasMore,
    empty: empty,
    itemCount: (list) => list.items.length + (list.hasMore ? 1 : 0),
    itemBuilder: (context, list, index) => index < list.items.length
        ? itemBuilder(list.items[index])
        : _NextPage(failure: list.moreFailure, onLoadMore: onLoadMore),
  );
}

/// The last row. Showing it loads the next page.
class _NextPage extends StatelessWidget {
  const _NextPage({required this.failure, required this.onLoadMore});

  final AppFailure? failure;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (failure case final failure?) {
      return Column(
        children: [
          Text(failureMessage(failure, l10n), textAlign: TextAlign.center),
          TextButton(onPressed: onLoadMore, child: Text(l10n.commonRetry)),
        ],
      );
    }
    // Providers must not change while the screen is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) onLoadMore();
    });
    return const Center(child: CircularProgressIndicator());
  }
}
