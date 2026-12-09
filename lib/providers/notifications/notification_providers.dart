import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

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
    refreshNotifications(ref.invalidate);
  }

  Future<void> markNotificationsRead(Iterable<String> ids) async {
    await ref.read(notificationServiceProvider).markNotificationsRead(ids);
    refreshNotifications(ref.invalidate);
  }
}

/// `ref.invalidate` from a widget, or `container.invalidate` outside one.
typedef Invalidate = void Function(ProviderOrFamily provider);

void refreshNotifications(Invalidate invalidate) {
  invalidate(notificationsProvider);
  invalidate(unreadNotificationCountProvider);
}
