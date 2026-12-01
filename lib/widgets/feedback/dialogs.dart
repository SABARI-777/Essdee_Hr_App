import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';

/// Warning dialog for a step the user must finish first: white card, red
/// (!) icon and title, a line, then "Action Required: [message]" and a red
/// OK pill.
Future<void> showActionRequired(BuildContext context, String title, String message) {
  return showDialog<void>(
    context: context,
    builder: (context) => ActionRequiredDialog(title: title, message: message),
  );
}

class ActionRequiredDialog extends StatelessWidget {
  final String title;
  final String message;

  const ActionRequiredDialog({super.key, required this.title, required this.message});

  static const _red = Color(0xFFC62828);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shadowColor: const Color(0x33000000),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFEDEDED)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline_rounded, color: _red, size: 28),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(color: _red, fontSize: 21, fontWeight: FontWeight.w700)),
            const Divider(height: 28, color: Color(0xFFEEEEEE)),
            Text.rich(
              TextSpan(
                style: const TextStyle(color: AppColors.ink, fontSize: 15, height: 1.45),
                children: [
                  const TextSpan(text: 'Action Required: ', style: TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(text: message),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _red,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('OK', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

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
  return result ?? false;
}

/// Spinner overlay so [task] can't run twice; [task] must not navigate.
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

/// "Leave without saving?" with Keep editing / Leave. True only for Leave.
Future<bool> confirmLeaveWithoutSaving(BuildContext context) async {
  final leave = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Leave without saving?'),
      content: const Text('Your changes will be lost if you go back now.'),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep editing')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Leave')),
      ],
    ),
  );
  return leave ?? false; // tapped outside -> keep editing
}
