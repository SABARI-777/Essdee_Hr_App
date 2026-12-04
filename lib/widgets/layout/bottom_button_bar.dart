import 'package:material_ui/material_ui.dart';

/// White strip of equal-width buttons at the bottom of a page.
class BottomButtonBar extends StatelessWidget {
  final List<Widget> buttons;

  const BottomButtonBar({super.key, required this.buttons});

  @override
  Widget build(BuildContext context) {
    return Container(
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
    );
  }
}
