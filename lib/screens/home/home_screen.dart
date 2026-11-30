import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import 'widgets/drafts_section.dart';
import 'widgets/greeting_card.dart';
import 'widgets/quick_actions_bar.dart';
import '../../providers/employee/employee_providers.dart';
import '../../providers/requests/request_providers.dart';
import '../../models/models.dart';

/// Home tab body. The header (title, bell, avatar) and bottom navigation
/// live in MainShell because they are shared by all 3 tabs.
///
/// ConsumerWidget = StatelessWidget + access to Riverpod providers via `ref`.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    // invalidate = throw away cached data; next read fetches again.
    ref.invalidate(currentEmployeeProvider);
    ref.invalidate(myRequestsProvider); // drafts are computed from this
    await ref.read(myPendingRequestsProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ref.watch -> rebuild this widget whenever the provider's value changes.
    final employee = ref.watch(currentEmployeeProvider).value;
    final pendingAsync = ref.watch(myPendingRequestsProvider);

    return RefreshIndicator(
      onRefresh: () => _refresh(ref),
      child: CustomScrollView(
        // Always scrollable, so pull-to-refresh works even with little content.
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            sliver: SliverToBoxAdapter(
              child: GreetingCard(employee: employee),
            ),
          ),
          // Pinned: the shortcuts stay at the top while the list scrolls
          // (same as `position: sticky` in the HTML).
          PinnedHeaderSliver(
            child: Container(
              color: AppColors.canvas,
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              child: QuickActionsBar(
                onSelected: (category) =>
                    context.push('/request/new/${category.name}'),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 16),
            sliver: SliverToBoxAdapter(
              // AsyncValue has 3 states: loading, error, data.
              child: pendingAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => _ErrorView(
                  onRetry: () => ref.invalidate(myRequestsProvider),
                ),
                data: (requests) => DraftsSection(
                  pendingRequests: requests,
                  onRequestTap: (HrRequest r) => context.push('/request/${r.id}'),
                  onViewList: (category) =>
                      context.push('/requests/list/drafts/${category.name}'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorView({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Text(
            "Couldn't load your requests",
            style: TextStyle(color: AppColors.ink, fontSize: 14),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}