import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/requests/request_providers.dart';
import '../../widgets/widgets.dart';
import '../../models/models.dart';

enum RequestListKind {
  drafts,
  approvals;

  String titleFor(RequestCategory c) => switch (this) {
        RequestListKind.drafts => '${c.label} requests',
        RequestListKind.approvals => 'Approval requests',
      };
}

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
    }
        .toList();
  }

  void _open(HrRequest r) {
    switch (widget.kind) {
      case RequestListKind.drafts:
        context.push('/request/${r.id}');
      case RequestListKind.approvals:
        showRequestDetails(context, ref, r, canReview: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(myRequestsProvider(widget.category));
    final team = ref.watch(teamRequestsProvider(widget.category));

    final requests = combineAsync(mine, team).whenData((d) => _pick(d.$1, d.$2));

    return SubPageScaffold(
      title: widget.kind.titleFor(widget.category),
      body: AsyncBody(
        value: requests,
        onRetry: () {
          ref.invalidate(myRequestsProvider(widget.category));
          ref.invalidate(teamRequestsProvider(widget.category));
        },
        onRefresh: () => Future.wait([
          ref.refresh(myRequestsProvider(widget.category).future),
          ref.refresh(teamRequestsProvider(widget.category).future),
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
