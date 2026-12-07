import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'widgets/request_tab_header.dart';
import '../../providers/requests/request_providers.dart';
import '../../widgets/widgets.dart';
import '../../models/models.dart';

/// My approved and rejected requests of one category, paged from the server,
/// with a small All / Approved / Rejected filter. Drafts are on Home.
class MyRequestsScreen extends ConsumerStatefulWidget {
  const MyRequestsScreen({super.key});

  @override
  ConsumerState<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends ConsumerState<MyRequestsScreen> {
  RequestCategory _category = RequestCategory.leave;
  RequestStatus? _status; // null -> approved and rejected

  @override
  Widget build(BuildContext context) {
    final provider = requestHistoryProvider(RequestHistoryQuery(
      source: RequestHistorySource.mine,
      category: _category,
      status: _status,
    ));
    return Column(
      children: [
        RequestTabHeader(
          category: _category,
          onCategory: (c) => setState(() => _category = c),
          title: '${_category.label} requests',
          trailing: FilterMenuButton(
            options: const ['All', 'Approved', 'Rejected'],
            selected: _status?.label ?? 'All',
            onSelected: (label) => setState(() => _status =
                RequestStatus.values.where((s) => s.label == label).firstOrNull),
            iconFor: (label) => switch (label) {
              'Approved' => Icons.check_circle_outline_rounded,
              'Rejected' => Icons.highlight_off_rounded,
              _ => Icons.list_alt_rounded,
            },
          ),
        ),
        Expanded(
          child: PagedListView<HrRequest>(
            value: ref.watch(provider),
            emptyMessage: [
              'No',
              ?_status?.label.toLowerCase(),
              _category.label.toLowerCase(),
              'requests',
            ].join(' '),
            itemBuilder: (r) => RequestTile(
              request: r,
              onTap: () => showRequestDetails(context, ref, r, canReview: false),
            ),
            onLoadMore: () => ref.read(provider.notifier).loadMore(),
            onRetryLoadMore: () => ref.read(provider.notifier).retryLoadMore(),
            onRetry: () => ref.invalidate(provider),
            onRefresh: () => ref.refresh(provider.future),
          ),
        ),
      ],
    );
  }
}
