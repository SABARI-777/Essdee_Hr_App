import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/hr_notification.dart';
import '../core/cache.dart';
import '../core/service_providers.dart';

final notificationsProvider = FutureProvider.autoDispose<List<HrNotification>>((ref) {
  ref.cacheFor(listCacheDuration);
  return ref.watch(notificationServiceProvider).fetchNotifications();
});

final unreadNotificationCountProvider = FutureProvider.autoDispose<int>((ref) {
  ref.cacheFor(listCacheDuration);
  return ref.watch(notificationServiceProvider).fetchUnreadNotificationCount();
});

class NotificationActions {
  final WidgetRef ref;
  const NotificationActions(this.ref);

  Future<void> markNotificationRead(String id) async {
    await ref.read(notificationServiceProvider).markNotificationRead(id);
    refreshNotifications(ref);
  }

  Future<void> markNotificationsRead(Iterable<String> ids) async {
    await ref.read(notificationServiceProvider).markNotificationsRead(ids);
    refreshNotifications(ref);
  }
}

void refreshNotifications(WidgetRef ref) {
  ref.invalidate(notificationsProvider);
  ref.invalidate(unreadNotificationCountProvider);
}
