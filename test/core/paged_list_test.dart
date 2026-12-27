import 'dart:async';

import 'package:coretaqwa/core/widgets/paged_list.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _provider = AsyncNotifierProvider<_Numbers, PagedList<int>>(_Numbers.new);

class _Numbers extends PagedNotifier<int> {
  /// The answers to the next pages. The first page is never delayed.
  final pages = <Completer<List<int>>>[];

  @override
  bool watchDependencies() => true;

  @override
  String idOf(int item) => '$item';

  @override
  Future<List<int>> fetchPage({required int offset, required int limit}) {
    if (offset == 0) return Future.value(List.generate(limit, (i) => i));
    pages.add(Completer());
    return pages.last.future;
  }
}

void main() {
  test('a page requested before a refresh is ignored after it', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(_provider, (_, _) {});
    await container.read(_provider.future);
    final notifier = container.read(_provider.notifier);

    final before = notifier.loadMore();
    container.invalidate(_provider);
    await container.read(_provider.future);
    final after = notifier.loadMore();
    notifier.pages.first.complete([98, 99]);
    await before;
    expect(container.read(_provider).value!.items, hasLength(20));

    notifier.pages.last.complete([20, 21]);
    await after;
    expect(container.read(_provider).value!.items, List.generate(22, (i) => i));
  });
}
