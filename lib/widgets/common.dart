import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../data/api/api_client.dart';

/// Small helpers used by many screens.

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// "OK" dialog (HTML: notice()).
Future<void> showNotice(BuildContext context, String title, String message) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
      ],
    ),
  );
}

/// Cancel / Confirm dialog. Returns true only when Confirm is tapped.
Future<bool> showConfirm(BuildContext context, String title, String message) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Confirm'),
        ),
      ],
    ),
  );
  return result ?? false; // tapped outside -> null -> false
}

/// Label on the left, value on the right, line under it (.kv in the HTML).
class KeyValueRow extends StatelessWidget {
  final String label;
  final Widget value;
  final bool showDivider;

  KeyValueRow({super.key, required this.label, required String text, this.showDivider = true})
      : value = Text(text, style: const TextStyle(fontSize: 14, color: AppColors.ink));

  const KeyValueRow.widget({
    super.key,
    required this.label,
    required this.value,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(bottom: BorderSide(color: AppColors.line))
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Align(alignment: Alignment.centerLeft, child: value)),
        ],
      ),
    );
  }
}

/// Row of filter chips: one is selected (.chips in the HTML).
class ChoiceChipsRow extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  const ChoiceChipsRow({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final option in options)
            ChoiceChip(
              label: Text(option),
              selected: option == selected,
              onSelected: (_) => onSelected(option),
              showCheckmark: false,
              labelStyle: const TextStyle(fontSize: 12, color: AppColors.ink),
              backgroundColor: Colors.white,
              selectedColor: AppColors.soft,
              side: BorderSide(
                color: option == selected ? AppColors.midLine : AppColors.line,
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
        ],
      ),
    );
  }
}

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

/// Blocks the screen with a spinner while [task] runs, so it cannot be
/// tapped twice (approve, reject). [task] must not navigate.
Future<T> runBusy<T>(BuildContext context, Future<T> Function() task) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: Center(child: CircularProgressIndicator()),
    ),
  );
  try {
    return await task();
  } finally {
    navigator.pop();
  }
}

/// Section title (16px, semibold) used inside cards and lists.
class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.accent,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Small blue text button ("View List ›", "Mark all read").
class LinkButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const LinkButton(this.label, {super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.mid,
        textStyle: const TextStyle(fontSize: 12),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        minimumSize: const Size(0, 32),
      ),
      child: Text(label),
    );
  }
}

/// Combine two async values into one (both must be loaded).
/// While refreshing, the old values keep showing (no spinner flash).
AsyncValue<(A, B)> combineAsync<A, B>(AsyncValue<A> a, AsyncValue<B> b) {
  if (a.hasValue && b.hasValue) return AsyncData((a.requireValue, b.requireValue));
  if (a.hasError) return AsyncError(a.error!, a.stackTrace ?? StackTrace.current);
  if (b.hasError) return AsyncError(b.error!, b.stackTrace ?? StackTrace.current);
  return const AsyncLoading();
}
