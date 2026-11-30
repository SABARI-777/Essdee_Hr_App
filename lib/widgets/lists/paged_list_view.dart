import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../providers/core/paged.dart';
import '../feedback/async_body.dart';
import '../feedback/empty_state_card.dart';

/// Infinite-scroll list for a [PagedNotifier]. Rows are built lazily, and
/// the footer asks for the next page as soon as it scrolls into view
/// (also when the first page is too short to fill the screen).
class PagedListView<T> extends StatelessWidget {
  final AsyncValue<PagedState<T>> value;
  final Widget Function(T item) itemBuilder;
  final VoidCallback onLoadMore;
  final VoidCallback onRetryLoadMore;
  final VoidCallback onRetry;
  final Future<void> Function() onRefresh;
  final String emptyMessage;
  final String errorText;

  const PagedListView({
    super.key,
    required this.value,
    required this.itemBuilder,
    required this.onLoadMore,
    required this.onRetryLoadMore,
    required this.onRetry,
    required this.onRefresh,
    this.emptyMessage = 'No matching requests',
    this.errorText = "Couldn't load requests",
  });

  @override
  Widget build(BuildContext context) {
    return AsyncBody(
      value: value,
      onRetry: onRetry,
      onRefresh: onRefresh,
      errorText: errorText,
      builder: (page) {
        final isEmpty = page.items.isEmpty && !page.hasMore;
        return ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(10),
          itemCount: isEmpty ? 1 : page.items.length + 1,
          itemBuilder: (context, index) {
            if (isEmpty) return EmptyStateCard(message: emptyMessage);
            if (index < page.items.length) return itemBuilder(page.items[index]);
            return _PageFooter(page: page, onLoadMore: onLoadMore, onRetry: onRetryLoadMore);
          },
        );
      },
    );
  }
}

class _PageFooter extends StatelessWidget {
  final PagedState<Object?> page;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;

  const _PageFooter({required this.page, required this.onLoadMore, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final error = page.loadMoreError;
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(readableError(error, "Couldn't load more."),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      );
    }
    if (!page.hasMore) return const SizedBox(height: 8);
    // Built only when near the screen: ask for the next page after this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => onLoadMore());
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}
