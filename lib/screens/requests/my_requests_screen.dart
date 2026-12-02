import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'widgets/category_selector.dart';
import '../../providers/requests/request_providers.dart';
import '../../widgets/widgets.dart';
import '../../models/models.dart';

/// My approved or rejected requests of one category, paged from the server.
/// Drafts are on Home.
class MyRequestsScreen extends ConsumerStatefulWidget {
  const MyRequestsScreen({super.key});

  @override
  ConsumerState<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends ConsumerState<MyRequestsScreen> {
  RequestCategory _category = RequestCategory.leave;
  RequestStatus _status = RequestStatus.approved;

  @override
  Widget build(BuildContext context) {
    final provider = requestHistoryProvider(RequestHistoryQuery(
      source: RequestHistorySource.mine,
      category: _category,
      status: _status,
    ));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
          child: Column(
            children: [
              CategorySelector(
                selected: _category,
                onSelected: (c) => setState(() => _category = c),
              ),
              const SizedBox(height: 10),
              ChoiceChipsRow(
                options: const ['Approved', 'Rejected'],
                selected: _status.label,
                onSelected: (s) => setState(() => _status =
                    s == 'Approved' ? RequestStatus.approved : RequestStatus.rejected),
              ),
            ],
          ),
        ),
        Expanded(
          child: PagedListView<HrRequest>(
            value: ref.watch(provider),
            emptyMessage:
                'No ${_status.label.toLowerCase()} ${_category.label.toLowerCase()} requests',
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
