import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/requests/request_providers.dart';
import '../../widgets/widgets.dart';
import '../../models/models.dart';

/// Every draft (pending request) of mine in one category, from Home's View list.
class DraftListScreen extends ConsumerWidget {
  final RequestCategory category;

  const DraftListScreen({super.key, required this.category});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = ref.watch(myRequestsProvider(category));
    final drafts = mine.whenData((all) => [
          for (final r in all)
            if (r.category == category && r.status == RequestStatus.pending) r,
        ]);

    return SubPageScaffold(
      title: '${category.label} requests',
      body: AsyncBody(
        value: drafts,
        onRetry: () => ref.invalidate(myRequestsProvider(category)),
        onRefresh: () => ref.refresh(myRequestsProvider(category).future),
        refreshError: mine.error,
        builder: (drafts) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(10),
          children: [
            if (drafts.isEmpty)
              const EmptyStateCard(message: 'No matching requests')
            else
              for (final r in drafts)
                RequestTile(request: r, onTap: () => context.push('/request/${r.id}')),
          ],
        ),
      ),
    );
  }
}
