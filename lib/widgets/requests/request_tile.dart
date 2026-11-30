import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../models/hr_request.dart';
import '../layout/app_card.dart';
import 'category_icon.dart';
import '../feedback/status_badge.dart';

/// One row: [icon]  Title / subtitle   [badge] >
/// Shared by Home, the Requests tab and the list pages.
class RequestTile extends StatelessWidget {
  final HrRequest request;
  final VoidCallback? onTap;
  final bool showEmployee; // approvals: title = employee name instead of type

  const RequestTile({
    super.key,
    required this.request,
    this.onTap,
    this.showEmployee = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 36,
              height: 39,
              decoration: BoxDecoration(
                color: AppColors.soft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(request.category.icon, size: 21, color: AppColors.mid),
            ),
            const SizedBox(width: 10),
            // Expanded: take the remaining width so long titles get "..."
            // instead of overflowing.
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    showEmployee ? request.employee : request.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    request.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusBadge(status: request.status),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}
