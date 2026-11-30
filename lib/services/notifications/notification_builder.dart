import '../../models/hr_notification.dart';
import '../../models/hr_request.dart';

/// Notifications are built from the requests (not stored on the server),
/// because the custom request DocTypes don't create PWA Notifications:
///  - pending requests waiting for me -> "approval"
///  - my approved / rejected requests -> "update"
/// [extra] (e.g. the evaluation notification) is added, then newest first.
List<HrNotification> buildNotifications({
  required List<HrRequest> requests,
  required String myEmployeeId,
  required String myApproverId, // my User id, as stored in a request's approver field
  required Set<String> readIds,
  List<HrNotification> extra = const [],
}) {
  final list = <HrNotification>[...extra];
  for (final r in requests) {
    final NotificationKind kind;
    final isMine = r.employeeId == myEmployeeId;
    if (!isMine && r.approverId == myApproverId && r.status == RequestStatus.pending) {
      kind = NotificationKind.approval;
    } else if (isMine && r.status.isFinal) {
      kind = NotificationKind.update;
    } else {
      continue;
    }
    final id = '${kind.name}:${r.id}';
    list.add(HrNotification(
      id: id,
      kind: kind,
      createdAt: r.postingDate ?? r.fromDate,
      read: readIds.contains(id),
      requestId: r.id,
      category: r.category,
      employee: r.employee,
      status: r.status,
    ));
  }
  list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return list;
}
