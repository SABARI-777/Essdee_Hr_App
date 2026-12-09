import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../../models/hr_notification.dart';
import '../core/cache.dart';
import '../core/service_providers.dart';

/// The one loaded notification list; the unread count and read ticks come from it.
final notificationsProvider =
    AsyncNotifierProvider.autoDispose<NotificationsNotifier, List<HrNotification>>(NotificationsNotifier.new);

class NotificationsNotifier extends AsyncNotifier<List<HrNotification>> {
  @override
  Future<List<HrNotification>> build() {
    ref.cacheFor(listCacheDuration);
    return ref.watch(notificationServiceProvider).fetchNotifications();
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
