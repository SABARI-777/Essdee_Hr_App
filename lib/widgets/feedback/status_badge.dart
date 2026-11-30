import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../models/hr_request.dart';

/// Small pill like "• Pending" (.badge in the HTML).
class StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  /// For request statuses: Pending / Approved / Rejected.
  StatusBadge({super.key, required RequestStatus status})
      : label = status.label,
        color = colorFor(status);

  /// Any other label + color (evaluation "Draft", attendance "Present"...).
  const StatusBadge.custom({super.key, required this.label, required this.color});

  static Color colorFor(RequestStatus status) {
    switch (status) {
      case RequestStatus.pending:
        return AppColors.warn;
      case RequestStatus.approved:
        return AppColors.ok;
      case RequestStatus.rejected:
        return AppColors.bad;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: color),
          ),
        ],
      ),
    );
  }
}
