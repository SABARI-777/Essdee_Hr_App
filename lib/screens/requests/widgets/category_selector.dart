import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/hr_request.dart';
import '../../../widgets/category_icon.dart';

/// 4 boxes: Leaves / Permissions / Miss Punch / Comp Off (.cats in the HTML).
class CategorySelector extends StatelessWidget {
  final RequestCategory selected;
  final ValueChanged<RequestCategory> onSelected;

  const CategorySelector({super.key, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final category in RequestCategory.values) ...[
          if (category != RequestCategory.values.first) const SizedBox(width: 6),
          Expanded(child: _box(category)),
        ],
      ],
    );
  }

  Widget _box(RequestCategory category) {
    final isOn = category == selected;
    return Material(
      color: isOn ? AppColors.soft : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: isOn ? const Color(0xFFB7C7DA) : AppColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onSelected(category),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Icon(category.icon, size: 21, color: AppColors.accent),
              const SizedBox(height: 8),
              Text(
                category.pluralLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.ink,
                  fontWeight: isOn ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
