import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import 'bottom_button_bar.dart';

class SubPageScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget> actions;
  final List<Widget>? bottomButtons;

  const SubPageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.bottomButtons,
  });

  @override
  Widget build(BuildContext context) {
    final buttons = bottomButtons;
    final hasButtons = buttons != null && buttons.isNotEmpty;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.ink),
          // maybePop lets a page ask first (PopScope); nothing behind -> home.
          onPressed: () async {
            if (!await Navigator.maybePop(context) && context.mounted) context.go('/home');
          },
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: AppColors.accent,
          ),
        ),
        actions: [...actions, const SizedBox(width: 4)],
      ),
      // Clear of landscape notches and, without a button bar, of the system navigation bar
      // (Android 15+ draws apps edge to edge).
      body: SafeArea(top: false, bottom: !hasButtons, child: body),
      bottomNavigationBar: hasButtons ? BottomButtonBar(buttons: buttons) : null,
    );
  }
}
