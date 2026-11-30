import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../layout/app_card.dart';

/// Tray icon + message, e.g. "No pending requests" (.empty in the HTML).
class EmptyStateCard extends StatelessWidget {
  final String message;

  const EmptyStateCard({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Column(
          children: [
            const Icon(Icons.inbox_outlined, size: 30, color: AppColors.muted),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: AppColors.ink),
            ),
          ],
        ),
      ),
    );
  }
}
