import '../../models/hr_notification.dart';
import '../core/sample_data.dart';
import 'notification_builder.dart';

/// Notifications built on the device from requests and the evaluation form.
abstract interface class NotificationService {
  Future<List<HrNotification>> fetchNotifications();

  Future<int> fetchUnreadNotificationCount();

  Future<void> markNotificationRead(String id);

  Future<void> markAllNotificationsRead();
}

/// Built from the sample requests:
/// - pending requests waiting for me -> "approval"
/// - my approved / rejected requests -> "update"
/// - one "evaluation" notification for the published form
class SampleNotificationService implements NotificationService {
  final SampleData data;

  SampleNotificationService(this.data);

  @override
  Future<List<HrNotification>> fetchNotifications() async {
    await Future.delayed(SampleData.fakeDelay);
    return _build();
  }

  @override
  Future<int> fetchUnreadNotificationCount() async {
    await Future.delayed(SampleData.fakeDelay);
    return _build().where((n) => !n.read).length;
  }

  @override
  Future<void> markNotificationRead(String id) async {
    await Future.delayed(SampleData.fakeDelay);
    data.readNotificationIds.add(id);
    await data.save();
  }

  @override
  Future<void> markAllNotificationsRead() async {
    await Future.delayed(SampleData.fakeDelay);
    data.readNotificationIds.addAll(_build().map((n) => n.id));
    await data.save();
  }

  List<HrNotification> _build() {
    final evaluationId = 'evaluation:${data.me.id}';
    return buildNotifications(
      requests: data.requests,
      myEmployeeId: data.me.id,
      myApproverId: data.myUserId,
      readIds: data.readNotificationIds,
      extra: [
        HrNotification(
          id: evaluationId,
          kind: NotificationKind.evaluation,
          createdAt: DateTime(2026, 10, 22),
          read: data.readNotificationIds.contains(evaluationId),
        ),
      ],
    );
  }
}
