import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import 'dropdown_field.dart';

/// Small "filter ▾" pill showing [selected]; opens the app's dropdown list
/// under it, small and right aligned.
class FilterMenuButton extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;
  final IconData Function(String option)? iconFor;

  const FilterMenuButton({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.iconFor,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownAnchor(
      options: options,
      selected: selected,
      iconFor: iconFor,
      onPick: onSelected,
      menuWidth: 130,
      dense: true,
      builder: (context, isOpen, toggle) => Tooltip(
        message: 'Filter',
        child: Material(
          color: isOpen ? AppColors.soft : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: isOpen ? AppColors.midLine : AppColors.line),
          ),
          child: InkWell(
            onTap: toggle,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.filter_list_rounded, size: 16, color: AppColors.accent),
                  const SizedBox(width: 4),
                  Text(selected, style: const TextStyle(fontSize: 12, color: AppColors.ink)),
                  Icon(
                    isOpen ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: AppColors.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
