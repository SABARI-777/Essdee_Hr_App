import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/request_history_query.dart';

/// Items loaded so far for an infinite-scroll list.
class PagedState<T> {
  final List<T> items;
  final int nextStart;
  final bool hasMore;
  final bool isLoadingMore;
  final Object? loadMoreError; // the next page failed; items stay

  const PagedState({
    required this.items,
    required this.nextStart,
    required this.hasMore,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  PagedState<T> copyWith({bool? isLoadingMore, Object? loadMoreError}) => PagedState(
        items: items,
        nextStart: nextStart,
        hasMore: hasMore,
        isLoadingMore: isLoadingMore ?? this.isLoadingMore,
        loadMoreError: loadMoreError,
      );

  PagedState<T> append(PageResult<T> page) => PagedState(
        items: [...items, ...page.items],
        nextStart: page.nextStart,
        hasMore: page.hasMore,
      );
}

/// Base for paged lists: [build] loads the first page, [loadMore] the next.
/// Refreshing (ref.invalidate / ref.refresh) starts again from page one.
abstract class PagedNotifier<T> extends AsyncNotifier<PagedState<T>> {
  static const pageSize = 20;

  /// Bumped on every (re)build, so a page that arrives after a refresh is dropped.
  int _generation = 0;

  Future<PageResult<T>> fetchPage({required int start, required int limit});

  @override
  Future<PagedState<T>> build() async {
    _generation++;
    final page = await fetchPage(start: 0, limit: pageSize);
    return PagedState(items: page.items, nextStart: page.nextStart, hasMore: page.hasMore);
  }

  /// Safe to call often (the list calls it whenever its end is in view):
  /// does nothing while loading, after an error, or at the end.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || state.isLoading || !current.hasMore) return;
    if (current.isLoadingMore || current.loadMoreError != null) return;
    final generation = _generation;
    state = AsyncData(current.copyWith(isLoadingMore: true));
    try {
      final page = await fetchPage(start: current.nextStart, limit: pageSize);
      if (generation == _generation) state = AsyncData(current.append(page));
    } catch (error) {
      if (generation == _generation) state = AsyncData(current.copyWith(loadMoreError: error));
    }
  }

  /// "Retry" under the list after a failed page.
  Future<void> retryLoadMore() async {
    final current = state.value;
    if (current == null || current.loadMoreError == null) return;
    state = AsyncData(current.copyWith());
    await loadMore();
  }
}
