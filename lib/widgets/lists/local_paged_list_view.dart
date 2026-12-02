import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/core/paged.dart';
import 'paged_list_view.dart';

/// [PagedListView] for a list that arrives whole (the server can't page it):
/// shows 20, then 20 more each time the end scrolls into view. Give it a new
/// key when the filter changes, so it starts again from the first 20.
class LocalPagedListView<T> extends StatefulWidget {
  final AsyncValue<List<T>> value;

  /// Which items of [value] to list; null -> all. Filtering here, not with
  /// whenData, keeps the old list when a refresh fails.
  final bool Function(T item)? where;
  final Widget Function(T item) itemBuilder;
  final VoidCallback onRetry;
  final Future<void> Function() onRefresh;
  final String emptyMessage;
  final String errorText;

  const LocalPagedListView({
    super.key,
    required this.value,
    required this.itemBuilder,
    required this.onRetry,
    required this.onRefresh,
    this.where,
    this.emptyMessage = 'No matching requests',
    this.errorText = "Couldn't load requests",
  });

  @override
  State<LocalPagedListView<T>> createState() => _LocalPagedListViewState<T>();
}

class _LocalPagedListViewState<T> extends State<LocalPagedListView<T>> {
  int _shown = PagedNotifier.pageSize;

  Future<void> _refresh() {
    setState(() => _shown = PagedNotifier.pageSize);
    return widget.onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    // A failed refresh keeps the old list (whenData would drop it) with the error in a bar.
    final AsyncValue<PagedState<T>> page;
    if (value.hasValue) {
      final where = widget.where;
      final all = where == null
          ? value.requireValue
          : value.requireValue.where(where).toList();
      final items = all.take(_shown).toList();
      page = AsyncData(
        PagedState(
          items: items,
          nextStart: items.length,
          hasMore: items.length < all.length,
        ),
      );
    } else {
      page = value.isLoading
          ? const AsyncLoading()
          : AsyncError(value.error!, value.stackTrace ?? StackTrace.current);
    }
    return PagedListView<T>(
      value: page,
      refreshError: value.hasValue && !value.isLoading ? value.error : null,
      itemBuilder: widget.itemBuilder,
      emptyMessage: widget.emptyMessage,
      errorText: widget.errorText,
      onLoadMore: () => setState(() => _shown += PagedNotifier.pageSize),
      onRetryLoadMore: () {}, // nothing is fetched per page
      onRetry: widget.onRetry,
      onRefresh: _refresh,
    );
  }
}
