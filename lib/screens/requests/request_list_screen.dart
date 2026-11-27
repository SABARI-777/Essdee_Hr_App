import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/hr_request.dart';
import '../../models/request_history_query.dart';
import '../../providers/hr_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/paged_list_view.dart';
import '../../widgets/request_details_sheet.dart';
import '../../widgets/request_tile.dart';
import '../../widgets/sub_page_scaffold.dart';

/// Which list the "View List ›" button opened.
enum RequestListKind {
  drafts, // my pending (Home)
  approvals, // team pending, waiting for me (Requests tab)
  recents; // my approved / rejected (Requests tab)

  String titleFor(RequestCategory c) => switch (this) {
        RequestListKind.drafts => '${c.label} requests',
        RequestListKind.approvals => 'Approval requests',
        RequestListKind.recents => 'Recents',
      };
}

/// Full list for one group, with status filter chips (HTML: pages.history).
class RequestListScreen extends ConsumerStatefulWidget {
  final RequestListKind kind;
  final RequestCategory category;

  const RequestListScreen({super.key, required this.kind, required this.category});

  @override
  ConsumerState<RequestListScreen> createState() => _RequestListScreenState();
}

class _RequestListScreenState extends ConsumerState<RequestListScreen> {
  String _filter = 'All';

  List<HrRequest> _pick(List<HrRequest> mine, List<HrRequest> team) {
    final c = widget.category;
    return switch (widget.kind) {
      RequestListKind.drafts =>
        mine.where((r) => r.category == c && r.status == RequestStatus.pending),
      RequestListKind.approvals =>
        team.where((r) => r.category == c && r.status == RequestStatus.pending),
      RequestListKind.recents => throw StateError('Recents are paged: see _buildRecents'),
    }
        .toList();
  }

  void _open(HrRequest r) {
    switch (widget.kind) {
      case RequestListKind.drafts:
        context.push('/request/${r.id}');
      case RequestListKind.approvals:
        showRequestDetails(context, ref, r, canReview: true);
      case RequestListKind.recents:
        showRequestDetails(context, ref, r, canReview: false);
    }
  }

  /// Recents grow without limit, so they load page by page with the
  /// status chip as a server filter.
  RequestStatus? _historyStatus; // null -> all

  Widget _buildRecents() {
    final query = RequestHistoryQuery(
      source: RequestHistorySource.mine,
      category: widget.category,
      status: _historyStatus,
    );
    final provider = requestHistoryProvider(query);
    return SubPageScaffold(
      title: widget.kind.titleFor(widget.category),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            child: ChoiceChipsRow(
              options: const ['All', 'Approved', 'Rejected'],
              selected: _historyStatus?.label ?? 'All',
              onSelected: (label) => setState(() => _historyStatus =
                  RequestStatus.values.where((s) => s.label == label).firstOrNull),
            ),
          ),
          Expanded(
            child: PagedListView<HrRequest>(
              value: ref.watch(provider),
              itemBuilder: (r) => RequestTile(request: r, onTap: () => _open(r)),
              onLoadMore: () => ref.read(provider.notifier).loadMore(),
              onRetryLoadMore: () => ref.read(provider.notifier).retryLoadMore(),
              onRetry: () => ref.invalidate(provider),
              onRefresh: () => ref.refresh(provider.future),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.kind == RequestListKind.recents) return _buildRecents();
    final mine = ref.watch(myRequestsProvider);
    final team = ref.watch(teamRequestsProvider);

    // Wait for both lists, then pick the ones for this page.
    final requests = combineAsync(mine, team).whenData((d) => _pick(d.$1, d.$2));

    return SubPageScaffold(
      title: widget.kind.titleFor(widget.category),
      body: AsyncBody(
        value: requests,
        onRetry: () {
          ref.invalidate(myRequestsProvider);
          ref.invalidate(teamRequestsProvider);
        },
        onRefresh: () => Future.wait([
          ref.refresh(myRequestsProvider.future),
          ref.refresh(teamRequestsProvider.future),
        ]),
        refreshError: mine.error ?? team.error,
        builder: (all) {
          final statuses = {for (final r in all) r.status.label}.toList();
          final filtered =
              all.where((r) => _filter == 'All' || r.status.label == _filter).toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(10),
            children: [
              if (statuses.length > 1)
                ChoiceChipsRow(
                  options: ['All', ...statuses],
                  selected: _filter,
                  onSelected: (f) => setState(() => _filter = f),
                ),
              if (filtered.isEmpty)
                const EmptyStateCard(message: 'No matching requests')
              else
                for (final r in filtered)
                  RequestTile(
                    request: r,
                    showEmployee: widget.kind == RequestListKind.approvals,
                    onTap: () => _open(r),
                  ),
            ],
          );
        },
      ),
    );
  }
}
