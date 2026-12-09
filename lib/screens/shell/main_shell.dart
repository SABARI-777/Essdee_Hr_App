import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../models/models.dart';
import '../../providers/employee/employee_providers.dart';
import '../../providers/core/service_providers.dart';
import '../../providers/notifications/notification_providers.dart';
import '../../providers/requests/request_providers.dart';
import '../../widgets/widgets.dart';
import 'refresh_when_back.dart';

class MainShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  /// One per shell branch, in router order.
  static const _titles = ['Essdee HR', 'My Requests', 'Team Requests', 'Evaluation Forms'];
  static const _teamBranch = 2;

  static const _destinations = [
    FloatingNavItem(icon: Icons.home_outlined, selectedIcon: Icons.home_rounded, label: 'Home'),
    FloatingNavItem(
      icon: Icons.assignment_outlined,
      selectedIcon: Icons.assignment_rounded,
      label: 'My Requests',
    ),
    FloatingNavItem(icon: Icons.groups_outlined, selectedIcon: Icons.groups_rounded, label: 'Team Requests'),
    FloatingNavItem(
      icon: Icons.fact_check_outlined,
      selectedIcon: Icons.fact_check_rounded,
      label: 'Evaluation',
    ),
  ];

  /// True while a tapped push is opening, so quick repeated taps open it once.
  static bool _isOpeningPush = false;

  /// A tapped push opens its request, like a chat app opens the chat; otherwise the notification list.
  static Future<void> _openPush(BuildContext context, WidgetRef ref, Map<String, dynamic> data) async {
    if (_isOpeningPush) return;
    _isOpeningPush = true;
    try {
      await _showPush(context, ref, data);
    } catch (e) {
      debugPrint('Could not open the tapped push: $e');
      if (context.mounted) context.push('/notifications');
    } finally {
      _isOpeningPush = false;
    }
  }

  static Future<void> _showPush(BuildContext context, WidgetRef ref, Map<String, dynamic> data) async {
    refreshRequests(ref.invalidate);
    final requestId = data['name'];
    if (requestId is! String || requestId.isEmpty) {
      context.push('/notifications');
      return;
    }
    final me = await ref.read(currentEmployeeProvider.future);
    if (!context.mounted) return;
    bool waitsForMe(HrRequest r) => r.isAwaitingReviewBy(employeeId: me.id, userId: me.userId);
    final request = await openRequest(context, ref, requestId, canReview: waitsForMe);
    if (!context.mounted) return;
    if (request == null) {
      context.push('/notifications');
    } else {
      NotificationActions(ref).markNotificationRead('${waitsForMe(request) ? 'approval' : 'update'}:$requestId');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(unreadNotificationCountProvider).value ?? 0;
    final employee = ref.watch(currentEmployeeProvider).value;
    // Branch index of each tab shown; Team Requests only when someone reports to me.
    final tabs = [
      for (var i = 0; i < _destinations.length; i++)
        // Also while open, so the bar never highlights Home over the Team page.
        if (i != _teamBranch || (employee?.hasTeam ?? false) || i == navigationShell.currentIndex) i,
    ];
    final current = navigationShell.currentIndex;
    ref.listen(pushReceivedProvider, (_, _) => refreshRequests(ref.invalidate));
    ref.listen(pushOpenedProvider, (_, next) {
      final data = next.value?.$2;
      if (data != null) _openPush(context, ref, data);
    });

    // Back on any other tab goes Home; Back on Home asks before leaving the app.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (current != 0) return navigationShell.goBranch(0);
        if (await confirmExitApp(context)) await SystemNavigator.pop();
      },
      child: RefreshWhenBack(child: _scaffold(context, unreadCount, employee, tabs, current)),
    );
  }

  Widget _scaffold(BuildContext context, int unreadCount, Employee? employee, List<int> tabs, int current) {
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
      // The bar floats over the page; tab lists pad by MediaQuery bottom.
      extendBody: true,
      // Clear of landscape notches; tab lists pad the bottom themselves.
      body: SafeArea(top: false, bottom: false, child: navigationShell), // slides: SlidingBranchContainer
      bottomNavigationBar: FloatingNavBar(
        items: [for (final i in tabs) _destinations[i]],
        selectedIndex: tabs.contains(current) ? tabs.indexOf(current) : 0,
        // Tapping the current tab again resets it to its first page.
        onSelected: (index) => navigationShell.goBranch(
          tabs[index],
          initialLocation: tabs[index] == current,
        ),
      ),
    );
  }
}

