import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';

/// Warning dialog for a step the user must finish first:
/// ⚠ red [title], then "Action Required: [message]".
Future<void> showActionRequired(
  BuildContext context,
  String title,
  String message,
) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.warning_rounded, color: Colors.orange, size: 26),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.bad,
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      content: Text.rich(
        TextSpan(
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 15,
            height: 1.4,
          ),
          children: [
            const TextSpan(
              text: 'Action Required: ',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: message),
          ],
        ),
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.mid,
            shape: const StadiumBorder(),
          ),
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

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
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

/// Cancel / Confirm dialog. Returns true only when Confirm is tapped.
Future<bool> showConfirm(
  BuildContext context,
  String title,
  String message,
) async {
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
