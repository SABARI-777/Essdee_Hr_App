import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import 'widgets/drafts_section.dart';
import 'widgets/greeting_card.dart';
import 'widgets/quick_actions_bar.dart';
import '../../providers/employee/employee_providers.dart';
import '../../providers/notifications/notification_providers.dart';
import '../../providers/requests/request_providers.dart';
import '../../models/models.dart';
import '../../widgets/widgets.dart';

/// Home tab body; the header and bottom navigation live in MainShell.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(currentEmployeeProvider);
    ref.invalidate(myRequestsProvider); // drafts are computed from this
    refreshNotifications(ref.invalidate); // the header's unread count
    try {
      await ref.read(myPendingRequestsProvider.future);
    } catch (_) {
      // Shown below: the error view, or the "Couldn't refresh" bar over the old list.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final employee = ref.watch(currentEmployeeProvider).value;
    final pendingAsync = ref.watch(myPendingRequestsProvider);

    return RefreshIndicator(
      onRefresh: () => _refresh(ref),
      child: CustomScrollView(
        // Always scrollable, so pull-to-refresh works even with little content.
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            sliver: SliverToBoxAdapter(
              child: GreetingCard(employee: employee),
            ),
          ),
          // Pinned: the shortcuts stay at the top while the list scrolls,
          // with a gap above so they don't touch the app bar.
          PinnedHeaderSliver(
            child: Container(
              color: AppColors.canvas,
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
              child: QuickActionsBar(
                onSelected: (category) =>
                    context.push('/request/new/${category.name}'),
              ),
            ),
          ),
          SliverPadding(
            // Room for the floating tab bar.
            padding: EdgeInsets.fromLTRB(10, 4, 10, 16 + MediaQuery.paddingOf(context).bottom),
            sliver: SliverToBoxAdapter(
              child: pendingAsync.when(
                skipError: true, // keep the old list, with the bar below, when a refresh fails
                loading: () => const SkeletonList(count: 3, padding: EdgeInsets.zero),
                error: (error, _) => LoadErrorView(
                  title: "Couldn't load your requests",
                  error: error,
                  onRetry: () => ref.invalidate(myRequestsProvider),
                ),
                data: (requests) => Column(
                  children: [
                    if (pendingAsync.hasError && !pendingAsync.isLoading)
                      RefreshFailedBar(error: pendingAsync.error!, onRetry: () => ref.invalidate(myRequestsProvider)),
                    DraftsSection(
                      pendingRequests: requests,
                      onRequestTap: (HrRequest r) => context.push('/request/${r.id}'),
                      onViewList: (category) => context.push('/requests/list/drafts/${category.name}'),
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
