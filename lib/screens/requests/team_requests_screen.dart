import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'widgets/category_selector.dart';
import '../../providers/requests/request_providers.dart';
import '../../widgets/widgets.dart';
import '../../models/models.dart';

/// Pending requests waiting for my approval; shown only when someone reports
/// to me. Approved and rejected ones open from the bottom button.
class TeamRequestsScreen extends ConsumerStatefulWidget {
  const TeamRequestsScreen({super.key});

  @override
  ConsumerState<TeamRequestsScreen> createState() => _TeamRequestsScreenState();
}

class _TeamRequestsScreenState extends ConsumerState<TeamRequestsScreen> {
  RequestCategory _category = RequestCategory.leave;

  Future<void> _refresh() async {
    try {
      final _ = await ref.refresh(teamRequestsProvider(_category).future);
    } catch (_) {
      // Shown by AsyncBody (error screen or "Couldn't refresh" bar).
    }
  }

  @override
  Widget build(BuildContext context) {
    final teamAsync = ref.watch(teamRequestsProvider(_category));

    return AsyncBody(
      value: teamAsync,
      onRetry: _refresh,
      refreshError: teamAsync.error,
      errorText: "Couldn't load requests",
      builder: (team) {
        final approvals = team
            .where((r) => r.category == _category && r.status == RequestStatus.pending)
            .toList();
        final hasReviewed =
            team.any((r) => r.category == _category && r.status.isFinal);

        return Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(10),
                  children: [
                    CategorySelector(
                      selected: _category,
                      onSelected: (c) => setState(() => _category = c),
                    ),
                    const SizedBox(height: 10),
                    RequestGroup(
                      title: 'Approval requests',
                      requests: approvals,
                      showEmployee: true,
                      onRequestTap: (r) =>
                          showRequestDetails(context, ref, r, canReview: true),
                      onViewList: () =>
                          context.push('/requests/list/approvals/${_category.name}'),
                    ),
                    if (approvals.isEmpty)
                      EmptyStateCard(
                        message: 'No pending ${_category.label.toLowerCase()} requests',
                      ),
                  ],
                ),
              ),
            ),
            if (hasReviewed)
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: PrimaryButton(
                  label: 'Approved and Rejected Requests',
                  onPressed: () =>
                      context.push('/requests/reviewed/${_category.name}'),
                ),
              ),
          ],
        );
      },
    );
  }
}
