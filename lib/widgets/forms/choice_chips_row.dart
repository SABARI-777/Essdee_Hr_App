import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';

/// Filter chips, always left-aligned at the top of their area.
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
      child: Align(
        alignment: Alignment.centerLeft,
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
                  color: option == selected
                      ? AppColors.midLine
                      : AppColors.line,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
