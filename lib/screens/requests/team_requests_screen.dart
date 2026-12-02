import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'widgets/request_tab_header.dart';
import '../../providers/core/paged.dart';
import '../../providers/requests/request_providers.dart';
import '../../widgets/widgets.dart';
import '../../models/models.dart';

/// Every pending request waiting for my approval, shown 20 more at a time as
/// the list scrolls; only when someone reports to me. Approved and rejected
/// ones open from the bottom button.
class TeamRequestsScreen extends ConsumerStatefulWidget {
  const TeamRequestsScreen({super.key});

  @override
  ConsumerState<TeamRequestsScreen> createState() => _TeamRequestsScreenState();
}

class _TeamRequestsScreenState extends ConsumerState<TeamRequestsScreen> {
  RequestCategory _category = RequestCategory.leave;

  /// The approval methods return the whole pending list, so pages are cut here.
  int _shown = PagedNotifier.pageSize;

  Future<void> _refresh() async {
    setState(() => _shown = PagedNotifier.pageSize);
    try {
      final _ = await ref.refresh(teamRequestsProvider(_category).future);
    } catch (_) {
      // Shown by AsyncBody (error screen or "Couldn't refresh" bar).
    }
  }

  @override
  Widget build(BuildContext context) {
    final teamAsync = ref.watch(teamRequestsProvider(_category));
    final team = teamAsync.value ?? const <HrRequest>[];
    final hasReviewed = team.any((r) => r.category == _category && r.status.isFinal);

    final page = teamAsync.whenData((team) {
      final pending = team
          .where((r) => r.category == _category && r.status == RequestStatus.pending)
          .toList();
      final items = pending.take(_shown).toList();
      return PagedState<HrRequest>(
        items: items,
        nextStart: items.length,
        hasMore: items.length < pending.length,
      );
    });

    return Column(
      children: [
        RequestTabHeader(
          category: _category,
          onCategory: (c) => setState(() {
            _category = c;
            _shown = PagedNotifier.pageSize;
          }),
          title: 'Approval requests',
        ),
        Expanded(
          child: PagedListView<HrRequest>(
            value: page,
            emptyMessage: 'No pending ${_category.label.toLowerCase()} requests',
            itemBuilder: (r) => RequestTile(
              request: r,
              showEmployee: true,
              onTap: () => showRequestDetails(context, ref, r, canReview: true),
            ),
            onLoadMore: () => setState(() => _shown += PagedNotifier.pageSize),
            onRetryLoadMore: () {}, // nothing loads per page: the list is already here
            onRetry: _refresh,
            onRefresh: _refresh,
          ),
        ),
        if (hasReviewed)
          BottomButtonBar(buttons: [
            PrimaryButton(
              label: 'Approved and Rejected Requests',
              onPressed: () => context.push('/requests/reviewed/${_category.name}'),
            ),
          ]),
      ],
    );
  }
}
