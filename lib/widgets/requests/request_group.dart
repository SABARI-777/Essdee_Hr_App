import 'package:material_ui/material_ui.dart';

import '../../models/hr_request.dart';
import '../buttons/app_buttons.dart';
import '../layout/section_title.dart';
import 'request_tile.dart';

/// "Approval requests" / "Recents" block: title, first 3 tiles,
/// "View List ›" when there are more (HTML: section()).
class RequestGroup extends StatelessWidget {
  final String title;
  final List<HrRequest> requests;
  final bool showEmployee;
  final ValueChanged<HrRequest> onRequestTap;
  final VoidCallback onViewList;

  static const int maxTiles = 3;

  const RequestGroup({
    super.key,
    required this.title,
    required this.requests,
    required this.onRequestTap,
    required this.onViewList,
    this.showEmployee = false,
  });

  @override
  Widget build(BuildContext context) {
    if (requests.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(
            title,
            trailing: requests.length > maxTiles
                ? LinkButton('View List ›', onPressed: onViewList)
                : null,
          ),
          const SizedBox(height: 6),
          for (final r in requests.take(maxTiles))
            RequestTile(
              request: r,
              showEmployee: showEmployee,
              onTap: () => onRequestTap(r),
            ),
        ],
      ),
    );
  }
}
