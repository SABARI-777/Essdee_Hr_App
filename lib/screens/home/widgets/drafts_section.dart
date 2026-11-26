import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/hr_request.dart';
import '../../../widgets/empty_state_card.dart';
import '../../../widgets/request_tile.dart';

/// "Your Drafts" area: one group per category, max 3 tiles each,
/// "View List ›" when a group has more than 3.
class DraftsSection extends StatelessWidget {
  final List<HrRequest> pendingRequests;
  final ValueChanged<HrRequest> onRequestTap;
  final ValueChanged<RequestCategory> onViewList;

  static const int maxTilesPerGroup = 3;

  const DraftsSection({
    super.key,
    required this.pendingRequests,
    required this.onRequestTap,
    required this.onViewList,
  });

  @override
  Widget build(BuildContext context) {
    if (pendingRequests.isEmpty) {
      return const EmptyStateCard(message: 'No pending requests');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 4, bottom: 6),
          child: Text(
            'Your Drafts',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.accent),
          ),
        ),
        for (final category in RequestCategory.values)
          _buildGroup(category, pendingRequests.where((r) => r.category == category).toList()),
      ],
    );
  }

  Widget _buildGroup(RequestCategory category, List<HrRequest> items) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${category.label} requests',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accent,
                  ),
                ),
              ),
              if (items.length > maxTilesPerGroup)
                TextButton(
                  onPressed: () => onViewList(category),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.mid,
                    textStyle: const TextStyle(fontSize: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 32),
                  ),
                  child: const Text('View List ›'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (final request in items.take(maxTilesPerGroup))
            RequestTile(request: request, onTap: () => onRequestTap(request)),
        ],
      ),
    );
  }
}
