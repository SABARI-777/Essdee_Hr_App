import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/hr_notification.dart';
import '../../models/hr_request.dart';
import '../../providers/hr_actions.dart';
import '../../providers/hr_providers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/request_details_sheet.dart';
import '../../widgets/sub_page_scaffold.dart';

/// Notifications list with filter chips (HTML: pages.notif).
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
    final actions = HrActions(ref);
    if (!n.read) actions.markNotificationRead(n.id); // no need to wait

    if (n.kind == NotificationKind.evaluation) {
      context.push('/evaluation/form');
      return;
    }
    final request = await ref.read(requestByIdProvider(n.requestId!).future);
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

    return SubPageScaffold(
      title: 'Notifications',
      actions: [
        LinkButton(
          'Mark all read',
          onPressed: () => HrActions(ref).markAllNotificationsRead(),
        ),
      ],
      body: AsyncBody(
        value: async,
        onRetry: () => ref.invalidate(notificationsProvider),
        onRefresh: () {
          ref.invalidate(unreadNotificationCountProvider);
          return ref.refresh(notificationsProvider.future);
        },
        errorText: "Couldn't load notifications",
        builder: (all) {
          final list = all.where(_matches).toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(10),
            children: [
              ChoiceChipsRow(
                options: _filters,
                selected: _filter,
                onSelected: (f) => setState(() => _filter = f),
              ),
              if (list.isEmpty)
                const EmptyStateCard(message: 'No notifications')
              else
                for (final n in list) _NotificationTile(n, onTap: () => _open(n)),
            ],
          );
        },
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
        // Unread: blue-ish border (HTML: border-color:#B7C7DA)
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
