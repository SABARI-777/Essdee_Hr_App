import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../services/core/api_client.dart';

/// Shows loading spinner / error with retry / data for an AsyncValue.
///
/// Once data has loaded it stays on screen: while refreshing, and when a
/// refresh fails (a "Couldn't refresh" bar appears above it instead).
/// [onRefresh] adds pull-to-refresh; the list it wraps needs
/// AlwaysScrollableScrollPhysics so short lists can be pulled too.
class AsyncBody<T> extends StatelessWidget {
  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;
  final Future<void> Function()? onRefresh;

  /// Error of a failed refresh when [value] was combined from several
  /// providers (combineAsync keeps the data but drops their errors).
  final Object? refreshError;
  final String errorText;

  const AsyncBody({
    super.key,
    required this.value,
    required this.builder,
    required this.onRetry,
    this.onRefresh,
    this.refreshError,
    this.errorText = "Couldn't load data",
  });

  @override
  Widget build(BuildContext context) {
    if (!value.hasValue) {
      return value.isLoading
          ? const Center(
              child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()),
            )
          : _LoadError(title: errorText, error: value.error, onRetry: onRetry);
    }
    final data = builder(value.requireValue);
    final content = onRefresh == null ? data : RefreshIndicator(onRefresh: _refresh, child: data);
    final staleError = refreshError ?? value.error;
    if (staleError == null || value.isLoading) return content;
    return Column(
      children: [
        _RefreshFailedBar(error: staleError, onRetry: onRetry),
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

/// Readable text for any error thrown by a repository or action.
String readableError(Object error, String fallback) =>
    error is ApiException ? error.message : fallback;

class _LoadError extends StatelessWidget {
  final String title;
  final Object? error;
  final VoidCallback onRetry;

  const _LoadError({required this.title, required this.error, required this.onRetry});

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

class _RefreshFailedBar extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;

  const _RefreshFailedBar({required this.error, required this.onRetry});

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
