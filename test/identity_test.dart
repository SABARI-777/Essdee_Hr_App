import 'package:essdee_hr/services/notifications/notification_builder.dart';
import 'package:essdee_hr/models/hr_notification.dart';
import 'package:essdee_hr/models/hr_request.dart';
import 'package:flutter_test/flutter_test.dart';

/// Two employees named JOHN: people are told apart by id, never by name.
void main() {
  HrRequest request(String id, String employeeId, {String approverId = '', RequestStatus? status}) => HrRequest(
        id: id,
        category: RequestCategory.leave,
        employee: 'JOHN',
        employeeId: employeeId,
        approver: 'JOHN',
        approverId: approverId,
        status: status ?? RequestStatus.pending,
        fromDate: DateTime(2026, 11, 3),
      );

  List<HrNotification> notificationsFor(List<HrRequest> requests) => buildNotifications(
        requests: requests,
        myEmployeeId: 'HR-EMP-00001',
        myApproverId: 'john@essdee.fit',
        readIds: const {},
      );

  test('the other JOHN asking me to approve is an approval notification', () {
    final list = notificationsFor([request('L1', 'HR-EMP-00009', approverId: 'john@essdee.fit')]);
    expect(list.single.kind, NotificationKind.approval);
  });

  test("the other JOHN's approved request is not my update", () {
    final list = notificationsFor([request('L2', 'HR-EMP-00009', status: RequestStatus.approved)]);
    expect(list, isEmpty);
  });

  test('my approved request is my update', () {
    final list = notificationsFor([request('L3', 'HR-EMP-00001', status: RequestStatus.approved)]);
    expect(list.single.kind, NotificationKind.update);
  });

  test('a request for the other approver named JOHN is not mine to review', () {
    final list = notificationsFor([request('L4', 'HR-EMP-00009', approverId: 'john2@essdee.fit')]);
    expect(list, isEmpty);
  });
}
