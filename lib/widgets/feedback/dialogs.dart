import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';

/// Warning dialog for a step the user must finish first:
/// "Action Required: [message]" with an OK pill.
Future<void> showActionRequired(BuildContext context, String title, String message) {
  return showDialog<void>(
    context: context,
    builder: (context) => WarningDialog(
      title: title,
      lead: 'Action Required: ',
      message: message,
      actions: [WarningButton(label: 'OK', onPressed: () => Navigator.pop(context))],
    ),
  );
}

/// "Leave without saving?" with Keep editing / Leave. True only for Leave.
Future<bool> confirmLeaveWithoutSaving(BuildContext context) async {
  final leave = await showDialog<bool>(
    context: context,
    builder: (context) => WarningDialog(
      title: 'Leave without saving?',
      lead: 'Unsaved Changes: ',
      message: 'Your changes will be lost if you go back now.',
      actions: [
        WarningButton(label: 'Keep editing', isOutlined: true, onPressed: () => Navigator.pop(context, false)),
        WarningButton(label: 'Leave', onPressed: () => Navigator.pop(context, true)),
      ],
    ),
  );
  return leave ?? false; // tapped outside -> keep editing
}

/// "Exit Essdee HR?" with Stay / Exit, for Back on Home. True only for Exit.
Future<bool> confirmExitApp(BuildContext context) async {
  final exit = await showDialog<bool>(
    context: context,
    builder: (context) => WarningDialog(
      title: 'Exit Essdee HR?',
      message: 'Do you want to close the app?',
      actions: [
        WarningButton(label: 'Stay', isOutlined: true, onPressed: () => Navigator.pop(context, false)),
        WarningButton(label: 'Exit', onPressed: () => Navigator.pop(context, true)),
      ],
    ),
  );
  return exit ?? false; // tapped outside -> stay
}

/// White card with a brand-purple (!) icon and title, a line, the bold [lead] and
/// [message], and the [actions] on the right.
class WarningDialog extends StatelessWidget {
  final String title;
  final String lead;
  final String message;
  final List<Widget> actions;

  const WarningDialog({
    super.key,
    required this.title,
    this.lead = '',
    required this.message,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shadowColor: AppColors.dialogShadow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.dialogBorder),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.error_outline_rounded, color: AppColors.accent, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(title, style: const TextStyle(color: AppColors.accent, fontSize: 17, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              const Divider(height: 18, color: AppColors.dialogDivider),
              Text.rich(
                TextSpan(
                  style: const TextStyle(color: AppColors.ink, fontSize: 14, height: 1.4),
                  children: [
                    TextSpan(text: lead, style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: message),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // Full width, so WrapAlignment.end can push the buttons right.
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 6,
                  children: actions,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Brand-purple pill button of a [WarningDialog]; outlined for the safe choice.
class WarningButton extends StatelessWidget {
  final String label;
  final bool isOutlined;
  final VoidCallback onPressed;

  const WarningButton({super.key, required this.label, required this.onPressed, this.isOutlined = false});

  @override
  Widget build(BuildContext context) {
    const shape = StadiumBorder();
    const padding = EdgeInsets.symmetric(horizontal: 16);
    const size = Size(0, 34);
    final text = Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600));
    return isOutlined
        ? OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.accent,
              side: const BorderSide(color: AppColors.accent),
              shape: shape,
              padding: padding,
              minimumSize: size,
            ),
            onPressed: onPressed,
            child: text,
          )
        : FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent,
              shape: shape,
              padding: padding,
              minimumSize: size,
            ),
            onPressed: onPressed,
            child: text,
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
    builder: (context) => WarningDialog(
      title: title,
      message: message,
      actions: [WarningButton(label: 'OK', onPressed: () => Navigator.pop(context))],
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
    builder: (context) => WarningDialog(
      title: title,
      message: message,
      actions: [
        WarningButton(label: 'Cancel', isOutlined: true, onPressed: () => Navigator.pop(context, false)),
        WarningButton(label: 'Confirm', onPressed: () => Navigator.pop(context, true)),
      ],
    ),
  );
  return result ?? false;
}

/// Spinner overlay so [task] can't run twice; [task] must not navigate.
Future<T> runBusy<T>(BuildContext context, Future<T> Function() task) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final spinner = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: Center(child: CircularProgressIndicator()),
    ),
  );
  navigator.push(spinner);
  try {
    return await task();
  } finally {
    // The task may have sent the app to /login or /update, which already
    // removed the spinner; only ever remove the spinner itself.
    if (spinner.isActive) navigator.removeRoute(spinner);
  }
}
