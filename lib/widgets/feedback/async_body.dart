import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../services/core/api_client.dart';
import 'skeleton.dart';

/// Loading / error with retry / data for an AsyncValue; loaded data stays visible while refreshing.
class AsyncBody<T> extends StatelessWidget {
  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;
  final Future<void> Function()? onRefresh;

  /// Refresh error when [value] was combined (combineAsync drops the providers' errors).
  final Object? refreshError;
  final String errorText;

  /// Shown until the first value arrives.
  final Widget loading;

  const AsyncBody({
    super.key,
    required this.value,
    required this.builder,
    required this.onRetry,
    this.onRefresh,
    this.refreshError,
    this.errorText = "Couldn't load data",
    // Clipped, not overflowing, when the space is short (a landscape phone).
    this.loading = const SingleChildScrollView(physics: NeverScrollableScrollPhysics(), child: SkeletonList()),
  });

  @override
  Widget build(BuildContext context) {
    if (!value.hasValue) {
      return value.isLoading
          ? loading
          : LoadErrorView(title: errorText, error: value.error, onRetry: onRetry);
    }
    final data = builder(value.requireValue);
    final content = onRefresh == null ? data : RefreshIndicator(onRefresh: _refresh, child: data);
    final staleError = refreshError ?? value.error;
    if (staleError == null || value.isLoading) return content;
    return Column(
      children: [
        RefreshFailedBar(error: staleError, onRetry: onRetry),
        Expanded(child: content),
      ],
    );
  }

  Future<void> _refresh() async {
    try {
      await onRefresh!();
    } catch (_) {
      // Shown by the "Couldn't refresh" bar; the old data stays.
    }
  }
}

String readableError(Object error, String fallback) =>
    error is ApiException ? error.message : fallback;

/// "Couldn't load" with the server's reason and a Try again button.
class LoadErrorView extends StatelessWidget {
  final String title;
  final Object? error;
  final VoidCallback onRetry;

  const LoadErrorView({super.key, required this.title, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final reason = error;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: const TextStyle(color: AppColors.ink, fontSize: 14)),
            if (reason is ApiException) ...[
              const SizedBox(height: 4),
              Text(reason.message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ],
            const SizedBox(height: 8),
            TextButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

/// Shown above data that stayed after a refresh failed.
class RefreshFailedBar extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;

  const RefreshFailedBar({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.soft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
        child: Row(
          children: [
            const Icon(Icons.sync_problem_rounded, size: 18, color: AppColors.bad),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                "Couldn't refresh. ${readableError(error, '')}".trim(),
                style: const TextStyle(fontSize: 12, color: AppColors.ink),
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
