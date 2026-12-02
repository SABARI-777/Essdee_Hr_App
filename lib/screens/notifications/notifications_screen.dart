import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../utils/formatters.dart';
import '../../providers/requests/request_providers.dart';
import '../../providers/notifications/notification_providers.dart';
import '../../widgets/widgets.dart';
import '../../models/models.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  static const _filters = ['All', 'Approvals', 'Updates', 'Evaluation'];
  String _filter = 'All';

  bool _matches(HrNotification n) => switch (_filter) {
        // Approvals: only those still waiting (HTML hides already-reviewed).
        'Approvals' => n.kind == NotificationKind.approval &&
            n.status == RequestStatus.pending,
        'Updates' => n.kind == NotificationKind.update,
        'Evaluation' => n.kind == NotificationKind.evaluation,
        _ => true,
      };

  Future<void> _open(HrNotification n) async {
    if (!n.read) NotificationActions(ref).markNotificationRead(n.id);

    if (n.kind == NotificationKind.evaluation) {
      context.push('/evaluation/form');
      return;
    }
    // Listened, not read: an unwatched auto-dispose lookup could be dropped mid-load.
    final lookup = ref.listenManual(requestByIdProvider(n.requestId!).future, (_, _) {});
    final HrRequest? request;
    try {
      request = await lookup.read();
    } finally {
      lookup.close();
    }
    if (!mounted) return;
    if (request == null) {
      showMessage(context, 'This request is no longer available.');
    } else if (n.kind == NotificationKind.approval &&
        request.status == RequestStatus.pending) {
      showRequestDetails(context, ref, request, canReview: true);
    } else {
      context.push('/request/${request.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(notificationsProvider);
    // "Mark all read" covers only the selected tab.
    final unreadInTab = [
      for (final n in async.value ?? const <HrNotification>[])
        if (!n.read && _matches(n)) n.id,
    ];

    return SubPageScaffold(
      title: 'Notifications',
      actions: [
        LinkButton(
          'Mark all read',
          onPressed: unreadInTab.isEmpty
              ? null
              : () => NotificationActions(ref).markNotificationsRead(unreadInTab),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            child: ChoiceChipsRow(
              options: _filters,
              selected: _filter,
              onSelected: (f) => setState(() => _filter = f),
            ),
          ),
          // Built from the request lists, so it arrives whole: 20 at a time here.
          Expanded(
            child: LocalPagedListView<HrNotification>(
              key: ValueKey(_filter), // a new tab starts at the first 20
              value: async,
              where: _matches,
              emptyMessage: 'No notifications',
              errorText: "Couldn't load notifications",
              itemBuilder: (n) => _NotificationTile(n, onTap: () => _open(n)),
              onRetry: () => ref.invalidate(notificationsProvider),
              onRefresh: () {
                ref.invalidate(unreadNotificationCountProvider);
                return ref.refresh(notificationsProvider.future);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final HrNotification n;
  final VoidCallback onTap;

  const _NotificationTile(this.n, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: n.read ? null : Border.all(color: AppColors.midLine),
        ),
        child: AppCard(
          padding: const EdgeInsets.all(12),
          onTap: onTap,
          child: Row(
            children: [
              Container(
                width: 36,
                height: 39,
                decoration: BoxDecoration(
                  color: AppColors.soft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  n.kind == NotificationKind.evaluation
                      ? Icons.fact_check_outlined
                      : n.category!.icon,
                  size: 21,
                  color: AppColors.mid,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n.title,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.ink,
                        fontWeight: n.read ? FontWeight.w400 : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${n.group} · ${formatNumericDate(n.createdAt)}',
                      style: const TextStyle(fontSize: 11, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              if (!n.read)
                Container(
                  key: const ValueKey('unread-dot'),
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: AppColors.bad,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
