import '../../models/evaluation.dart';
import '../../models/hr_notification.dart';
import '../../models/hr_request.dart';
import '../core/sample_data.dart';
import 'notification_builder.dart';

/// Lists the app already loaded, so the notifications don't fetch them a second time.
typedef LoadedLists = ({List<HrRequest> requests, Evaluation evaluation});

abstract interface class NotificationService {
  /// Without [loaded] the requests and evaluation are fetched here.
  Future<List<HrNotification>> fetchNotifications({LoadedLists? loaded});

  Future<void> markNotificationRead(String id);

  /// Marks the given notifications read, e.g. those of the selected tab.
  Future<void> markNotificationsRead(Iterable<String> ids);
}

class SampleNotificationService implements NotificationService {
  final SampleData data;

  SampleNotificationService(this.data);

  @override
  Future<List<HrNotification>> fetchNotifications({LoadedLists? loaded}) async {
    await Future.delayed(SampleData.fakeDelay);
    return _build();
  }

  @override
  Future<void> markNotificationRead(String id) async {
    await Future.delayed(SampleData.fakeDelay);
    data.readNotificationIds.add(id);
    await data.save();
  }

  @override
  Future<void> markNotificationsRead(Iterable<String> ids) async {
    await Future.delayed(SampleData.fakeDelay);
    data.readNotificationIds.addAll(ids);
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
          createdAt: SampleData.date(10, 22),
          read: data.readNotificationIds.contains(evaluationId),
        ),
      ],
    );
  }
}
