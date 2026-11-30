import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/hr_notification.dart';
import '../core/service_providers.dart';

final notificationsProvider = FutureProvider<List<HrNotification>>((ref) {
  return ref.watch(notificationServiceProvider).fetchNotifications();
});

/// Count for the red dot on the bell icon.
final unreadNotificationCountProvider = FutureProvider<int>((ref) {
  return ref.watch(notificationServiceProvider).fetchUnreadNotificationCount();
});

class NotificationActions {
  final WidgetRef ref;
  const NotificationActions(this.ref);

  Future<void> markNotificationRead(String id) async {
    await ref.read(notificationServiceProvider).markNotificationRead(id);
    refreshNotifications(ref);
  }

  Future<void> markAllNotificationsRead() async {
    await ref.read(notificationServiceProvider).markAllNotificationsRead();
    refreshNotifications(ref);
  }
}

void refreshNotifications(WidgetRef ref) {
  ref.invalidate(notificationsProvider);
  ref.invalidate(unreadNotificationCountProvider);
}
