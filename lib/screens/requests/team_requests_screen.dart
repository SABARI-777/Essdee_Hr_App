import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'widgets/request_tab_header.dart';
import '../../providers/requests/request_providers.dart';
import '../../widgets/widgets.dart';
import '../../models/models.dart';

/// Every pending request waiting for my approval, 20 more at a time as the
/// list scrolls; only when someone reports to me. Approved and rejected
/// ones open from the bottom button.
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
    final team = teamAsync.value ?? const <HrRequest>[];
    final hasReviewed = team.any(
      (r) => r.category == _category && r.status.isFinal,
    );
    // Landscape phone: a bottom button would leave almost no room for the list.
    final isShort = MediaQuery.sizeOf(context).height < 500;
    void openReviewed() => context.push('/requests/reviewed/${_category.name}');

    return Column(
      children: [
        RequestTabHeader(
          category: _category,
          onCategory: (c) => setState(() => _category = c),
          title: 'Approval requests',
          trailing: hasReviewed && isShort ? LinkButton('Approved and Rejected', onPressed: openReviewed) : null,
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: hasReviewed && !isShort, // the button below keeps it clear of the tab bar
            child: LocalPagedListView<HrRequest>(
              key: ValueKey(_category), // a new category starts at the first 20
              // The approval methods return the whole pending list: pages are cut in the app.
              value: teamAsync,
              where: (r) =>
                  r.category == _category && r.status == RequestStatus.pending,
              emptyMessage:
                  'No pending ${_category.label.toLowerCase()} requests',
              itemBuilder: (r) => RequestTile(
                request: r,
                showEmployee: true,
                onTap: () =>
                    showRequestDetails(context, ref, r, canReview: true),
              ),
              onRetry: _refresh,
              onRefresh: _refresh,
            ),
          ),
        ),
        if (hasReviewed && !isShort)
          BottomButtonBar(
            buttons: [PrimaryButton(label: 'Approved and Rejected Requests', onPressed: openReviewed)],
          ),
      ],
    );
  }
}
