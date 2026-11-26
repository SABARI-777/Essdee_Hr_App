import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/employee.dart';
import '../../../widgets/app_card.dart';

/// "Hey, KARTHIKEYAN 👋" + "Last Punch was at 01:50 pm".
/// [employee] is null while loading or if loading failed.
class GreetingCard extends StatelessWidget {
  final Employee? employee;

  const GreetingCard({super.key, required this.employee});

  @override
  Widget build(BuildContext context) {
    final name = employee?.name;
    final lastPunch = employee?.lastPunch;

    final punchText = employee == null
        ? ' '
        : lastPunch == null
            ? 'No punch recorded yet'
            : 'Last Punch was at ${formatClockTime(lastPunch)}';

    return SizedBox(
      width: double.infinity,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name == null ? 'Hey 👋' : 'Hey, $name 👋',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              punchText,
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}