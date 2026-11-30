import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';

/// Frame for pages opened on top of the tabs (forms, lists, profile...):
/// white top bar with a back arrow + title, optional bottom button bar.
/// Same as the HTML's page() helper.
class SubPageScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget> actions;
  final List<Widget>? bottomButtons; // shown side by side in a white bar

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
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.ink),
          // Opened directly (nothing behind)? fall back to home.
          onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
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
      body: body,
      bottomNavigationBar: buttons == null || buttons.isEmpty
          ? null
          : Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    for (var i = 0; i < buttons.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(child: buttons[i]),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}
