import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../providers/employee/employee_providers.dart';
import '../../providers/core/service_providers.dart';
import '../../providers/notifications/notification_providers.dart';
import '../../providers/requests/request_providers.dart';
import '../../widgets/widgets.dart';

/// The frame around the 3 main tabs: top bar + bottom navigation.
///
/// GoRouter's StatefulShellRoute gives us [navigationShell]:
///  - it shows the current tab's screen
///  - it keeps each tab alive, so scrolling position etc. is kept
///    when you switch tabs and come back.
class MainShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  static const _titles = ['Essdee HR', 'Requests', 'Evaluation Forms'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(unreadNotificationCountProvider).value ?? 0;
    final employee = ref.watch(currentEmployeeProvider).value;
    ref.listen(pushReceivedProvider, (_, _) => refreshRequests(ref));
    ref.listen(pushOpenedProvider, (_, _) {
      refreshRequests(ref);
      context.push('/notifications');
    });

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent, // no M3 tint when scrolling
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: Text(
          _titles[navigationShell.currentIndex],
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: AppColors.accent,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => context.push('/notifications'),
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              smallSize: 7,
              backgroundColor: AppColors.bad,
              child: const Icon(Icons.notifications_none_rounded, color: AppColors.ink),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: 'Profile',
              onPressed: () => context.push('/profile'),
              icon: EmployeeAvatar(employee: employee),
            ),
          ),
        ],
      ),
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        // Tapping the current tab again resets it to its first page.
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.soft,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w400,
            color: states.contains(WidgetState.selected)
                ? AppColors.accent
                : AppColors.muted,
          ),
        ),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined, color: AppColors.muted),
            selectedIcon: Icon(Icons.home_rounded, color: AppColors.accent),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined, color: AppColors.muted),
            selectedIcon: Icon(Icons.assignment_rounded, color: AppColors.accent),
            label: 'Requests',
          ),
          NavigationDestination(
            icon: Icon(Icons.fact_check_outlined, color: AppColors.muted),
            selectedIcon: Icon(Icons.fact_check_rounded, color: AppColors.accent),
            label: 'Evaluation',
          ),
        ],
      ),
    );
  }
}
