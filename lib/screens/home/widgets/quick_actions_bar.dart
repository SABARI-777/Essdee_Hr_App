import 'package:material_ui/material_ui.dart';

import '../../../constants/app_colors.dart';
import '../../../widgets/widgets.dart';
import '../../../models/models.dart';

/// The 4 shortcut buttons: Leave, Permission, Miss Punch, Comp Off.
class QuickActionsBar extends StatelessWidget {
  final ValueChanged<RequestCategory> onSelected;

  const QuickActionsBar({super.key, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Row(
        children: [
          for (final category in RequestCategory.values)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onSelected(category),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      Container(
                        width: 43,
                        height: 43,
                        decoration: BoxDecoration(
                          color: AppColors.canvas,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(category.icon, size: 23, color: AppColors.ink),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        category.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: AppColors.ink),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
