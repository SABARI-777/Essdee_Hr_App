import '../../models/hr_notification.dart';
import '../core/frappe_session.dart';
import '../evaluation/evaluation_service.dart';
import '../push/push_service.dart';
import '../requests/request_service.dart';
import 'notification_builder.dart';
import 'notification_service.dart';

/// Built from the server's requests and evaluation. Read state is the Read checkbox of the request's
/// FCM Notification rows (frappe_fcm), so every device of the user shows the same.
class FrappeNotificationService implements NotificationService {
  static const _serverPageLength = 100;

  final FrappeSession session;
  final RequestService requests;
  final EvaluationService evaluations;

  FrappeNotificationService(this.session, {required this.requests, required this.evaluations});

  /// "approval:HR-LAP-1" -> "HR-LAP-1".
  static String _requestId(String notificationId) => notificationId.substring(notificationId.indexOf(':') + 1);

  /// The user's FCM Notification rows (name, read) per request name.
  Future<Map<String, List<({String name, bool read})>>> _fetchInbox() async {
    final rows = await session.api.get('frappe_fcm.api.get_notifications', {
      'app_name': FcmPushService.appName,
      'page_length': _serverPageLength,
    }) as List;
    final byRequest = <String, List<({String name, bool read})>>{};
    for (final row in rows.cast<Map<String, dynamic>>()) {
      final request = row['reference_name'];
      if (request is! String) continue;
      byRequest.putIfAbsent(request, () => []).add((name: row['name'] as String, read: row['read'] == 1));
    }
    return byRequest;
  }

  @override
  Future<List<HrNotification>> fetchNotifications() async {
    final me = await session.me();
    final (mine, team, evaluation, inbox) = await (
      requests.fetchMyRequests(),
      requests.fetchTeamRequests(),
      evaluations.fetchEvaluation(),
      _fetchInbox(),
    ).wait;
    final allRequests = [...mine, ...team];
    // Unread only while a request has an unread row; no row (evaluation, older requests) counts as read.
    final unreadRequests = {
      for (final r in allRequests)
        if (inbox[r.id]?.any((row) => !row.read) ?? false) r.id,
    };
    final readIds = {
      for (final r in allRequests)
        if (!unreadRequests.contains(r.id)) ...['approval:${r.id}', 'update:${r.id}'],
      'evaluation:${evaluation.formId}',
    };
    return buildNotifications(
      requests: allRequests,
      myEmployeeId: me.employeeId,
      myApproverId: me.userId,
      readIds: readIds,
      extra: [
        if (evaluation.formId.isNotEmpty && !evaluation.isSubmitted)
          HrNotification(
            id: 'evaluation:${evaluation.formId}',
            kind: NotificationKind.evaluation,
            createdAt: DateTime.now(),
            read: true,
          ),
      ],
    );
  }

  @override
  Future<int> fetchUnreadNotificationCount() async => (await fetchNotifications()).where((n) => !n.read).length;

  @override
  Future<void> markNotificationRead(String id) => markNotificationsRead([id]);

  /// Ticks Read on the requests' unread FCM Notification rows.
  @override
  Future<void> markNotificationsRead(Iterable<String> ids) async {
    final requestIds = ids.map(_requestId).toSet();
    final inbox = await _fetchInbox();
    for (final requestId in requestIds) {
      for (final row in inbox[requestId] ?? const <({String name, bool read})>[]) {
        if (row.read) continue;
        await session.api.post('frappe_fcm.api.mark_read', {'name': row.name, 'app_name': FcmPushService.appName});
      }
    }
  }
}
