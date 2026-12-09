import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../../models/hr_notification.dart';
import '../../models/hr_request.dart';
import '../core/cache.dart';
import '../core/service_providers.dart';
import '../evaluation/evaluation_providers.dart';
import '../requests/request_providers.dart';

/// The one loaded notification list; the unread count and read ticks come from it.
final notificationsProvider =
    AsyncNotifierProvider.autoDispose<NotificationsNotifier, List<HrNotification>>(NotificationsNotifier.new);

class NotificationsNotifier extends AsyncNotifier<List<HrNotification>> {
  /// Built from the request lists and evaluation the screens load anyway, plus the server inbox.
  @override
  Future<List<HrNotification>> build() {
    final service = ref.watch(notificationServiceProvider);
    final lists = [
      for (final category in RequestCategory.values) ...[
        ref.watch(myRequestsProvider(category).future),
        ref.watch(teamRequestsProvider(category).future),
      ],
    ];
    final evaluation = ref.watch(evaluationProvider.future);
    return ref.cacheFor(listCacheDuration, () async {
      final (loadedLists, loadedEvaluation) = await (Future.wait(lists), evaluation).wait;
      return service.fetchNotifications(
        loaded: (requests: [for (final list in loadedLists) ...list], evaluation: loadedEvaluation),
      );
    });
  }

  /// Ticks them read on the server, then here, without loading the list again.
  Future<void> markRead(Iterable<String> ids) async {
    final marked = ids.toSet();
    await ref.read(notificationServiceProvider).markNotificationsRead(marked);
    final current = state.value;
    if (current == null || !ref.mounted) return;
    state = AsyncData([for (final n in current) marked.contains(n.id) ? n.copyWith(read: true) : n]);
  }
}

final unreadNotificationCountProvider = FutureProvider.autoDispose<int>(
  (ref) async => (await ref.watch(notificationsProvider.future)).where((n) => !n.read).length,
);

class NotificationActions {
  final WidgetRef ref;
  const NotificationActions(this.ref);

  Future<void> markNotificationRead(String id) => markNotificationsRead([id]);

  Future<void> markNotificationsRead(Iterable<String> ids) =>
      ref.read(notificationsProvider.notifier).markRead(ids);
}

/// `ref.invalidate` from a widget, or `container.invalidate` outside one.
typedef Invalidate = void Function(ProviderOrFamily provider);

void refreshNotifications(Invalidate invalidate) => invalidate(notificationsProvider);
