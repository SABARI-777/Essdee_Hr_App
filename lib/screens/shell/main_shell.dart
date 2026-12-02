import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../providers/employee/employee_providers.dart';
import '../../providers/core/service_providers.dart';
import '../../providers/notifications/notification_providers.dart';
import '../../providers/requests/request_providers.dart';
import '../../widgets/widgets.dart';

class MainShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  /// One per shell branch, in router order.
  static const _titles = ['Essdee HR', 'My Requests', 'Team Requests', 'Evaluation Forms'];
  static const _teamBranch = 2;

  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.home_outlined, color: AppColors.muted),
      selectedIcon: Icon(Icons.home_rounded, color: AppColors.accent),
      label: 'Home',
    ),
    NavigationDestination(
      icon: Icon(Icons.assignment_outlined, color: AppColors.muted),
      selectedIcon: Icon(Icons.assignment_rounded, color: AppColors.accent),
      label: 'My Requests',
    ),
    NavigationDestination(
      icon: Icon(Icons.groups_outlined, color: AppColors.muted),
      selectedIcon: Icon(Icons.groups_rounded, color: AppColors.accent),
      label: 'Team Requests',
    ),
    NavigationDestination(
      icon: Icon(Icons.fact_check_outlined, color: AppColors.muted),
      selectedIcon: Icon(Icons.fact_check_rounded, color: AppColors.accent),
      label: 'Evaluation',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(unreadNotificationCountProvider).value ?? 0;
    final employee = ref.watch(currentEmployeeProvider).value;
    // Branch index of each tab shown; Team Requests only when someone reports to me.
    final tabs = [
      for (var i = 0; i < _destinations.length; i++)
        if (i != _teamBranch || (employee?.hasTeam ?? false)) i,
    ];
    final current = navigationShell.currentIndex;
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
          _titles[current],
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
        selectedIndex: tabs.contains(current) ? tabs.indexOf(current) : 0,
        // Tapping the current tab again resets it to its first page.
        onDestinationSelected: (index) => navigationShell.goBranch(
          tabs[index],
          initialLocation: tabs[index] == current,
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
        destinations: [for (final i in tabs) _destinations[i]],
      ),
    );
  }
}
