import 'dart:convert';

import '../../models/hr_notification.dart';
import '../core/frappe_session.dart';
import '../core/hr_storage.dart';
import '../evaluation/evaluation_service.dart';
import '../requests/request_service.dart';
import 'notification_builder.dart';
import 'notification_service.dart';

/// Built from the server's requests and evaluation; read ids stay on the device.
class FrappeNotificationService implements NotificationService {
  final FrappeSession session;
  final RequestService requests;
  final EvaluationService evaluations;
  final HrStorage? _storage;

  FrappeNotificationService(this.session, {required this.requests, required this.evaluations, this._storage});

  // One list per user: another employee on the same phone starts fresh.
  static String _readNotificationsKey(String userId) => 'essdee_hr.frappe.read_notifications.$userId';

  Future<Set<String>> _readIds() async {
    final me = await session.me();
    return {...(jsonDecode(_storage?.read(_readNotificationsKey(me.userId)) ?? '[]') as List).cast<String>()};
  }

  Future<void> _saveReadIds(Iterable<String> ids) async {
    final me = await session.me();
    await _storage?.write(_readNotificationsKey(me.userId), jsonEncode(ids.toSet().toList()));
  }

  @override
  Future<List<HrNotification>> fetchNotifications() async {
    final me = await session.me();
    final (mine, team, evaluation) =
        await (requests.fetchMyRequests(), requests.fetchTeamRequests(), evaluations.fetchEvaluation()).wait;
    final readIds = await _readIds();
    final evaluationId = 'evaluation:${evaluation.formId}';
    return buildNotifications(
      requests: [...mine, ...team],
      myEmployeeId: me.employeeId,
      myApproverId: me.userId,
      readIds: readIds,
      extra: [
        if (evaluation.formId.isNotEmpty && !evaluation.isSubmitted)
          HrNotification(
            id: evaluationId,
            kind: NotificationKind.evaluation,
            createdAt: DateTime.now(),
            read: readIds.contains(evaluationId),
          ),
      ],
    );
  }

  @override
  Future<int> fetchUnreadNotificationCount() async => (await fetchNotifications()).where((n) => !n.read).length;

  @override
  Future<void> markNotificationRead(String id) async => _saveReadIds({...await _readIds(), id});

  @override
  Future<void> markAllNotificationsRead() async {
    final ids = (await fetchNotifications()).map((n) => n.id);
    await _saveReadIds({...await _readIds(), ...ids});
  }
}
