import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/hr_request.dart';
import '../../providers/hr_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/request_details_sheet.dart';
import '../../widgets/request_group.dart';
import '../../widgets/sub_page_scaffold.dart';
import 'widgets/category_selector.dart';

/// Requests tab: pick a category, then see
///  - "Approval requests": team requests waiting for me
///  - "Recents": my approved / rejected requests
///  - bottom button -> requests I already approved / rejected
class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({super.key});

  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  RequestCategory _category = RequestCategory.leave;

  Future<void> _refresh() async {
    try {
      await Future.wait([
        ref.refresh(myRequestsProvider.future),
        ref.refresh(teamRequestsProvider.future),
      ]);
    } catch (_) {
      // Shown by AsyncBody (error screen or "Couldn't refresh" bar).
    }
  }

  @override
  Widget build(BuildContext context) {
    final myAsync = ref.watch(myRequestsProvider);
    final teamAsync = ref.watch(teamRequestsProvider);

    // Show data only when both lists have loaded.
    final both = combineAsync(myAsync, teamAsync);

    return AsyncBody(
      value: both,
      onRetry: _refresh,
      refreshError: myAsync.error ?? teamAsync.error,
      errorText: "Couldn't load requests",
      builder: (data) {
        final (mine, team) = data;
        final approvals = team
            .where((r) => r.category == _category && r.status == RequestStatus.pending)
            .toList();
        final recents =
            mine.where((r) => r.category == _category && r.status.isFinal).toList();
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
                    RequestGroup(
                      title: 'Recents',
                      requests: recents,
                      onRequestTap: (r) =>
                          showRequestDetails(context, ref, r, canReview: false),
                      onViewList: () =>
                          context.push('/requests/list/recents/${_category.name}'),
                    ),
                    if (approvals.isEmpty && recents.isEmpty)
                      EmptyStateCard(
                        message: 'No ${_category.label.toLowerCase()} requests',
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
