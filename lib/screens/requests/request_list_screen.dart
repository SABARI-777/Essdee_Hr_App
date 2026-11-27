import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/hr_request.dart';
import '../../providers/hr_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/empty_state_card.dart';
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
      RequestListKind.recents =>
        mine.where((r) => r.category == c && r.status.isFinal),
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

  @override
  Widget build(BuildContext context) {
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
