import 'package:essdee_hr/models/models.dart';
import 'package:essdee_hr/services/notifications/notification_builder.dart';
import 'package:flutter_test/flutter_test.dart';

HrRequest _request({String employeeId = 'E2', String approverId = 'me@x', RequestStatus status = RequestStatus.pending}) =>
    HrRequest(
      id: 'R1',
      category: RequestCategory.leave,
      employee: 'PRIYA',
      employeeId: employeeId,
      fromDate: DateTime(2026, 12, 9),
      approverId: approverId,
      status: status,
    );

bool _mayReview(HrRequest r) => r.isAwaitingReviewBy(employeeId: 'E1', userId: 'me@x');

void main() {
  test('I may review a pending request of someone else that is sent to me', () {
    expect(_mayReview(_request()), isTrue);
  });

  test('not a request sent to another approver', () {
    expect(_mayReview(_request(approverId: 'boss@x')), isFalse);
  });

  test('not my own request, even if I am named its approver', () {
    expect(_mayReview(_request(employeeId: 'E1')), isFalse);
  });

  test('not an approved or rejected request', () {
    expect(_mayReview(_request(status: RequestStatus.approved)), isFalse);
  });

  test('not when my user id is unknown, even if the approver is blank too', () {
    expect(_request(approverId: '').isAwaitingReviewBy(employeeId: 'E1', userId: ''), isFalse);
  });

  test('approval notifications use the same rule', () {
    final list = buildNotifications(
      requests: [_request(), _request(approverId: 'boss@x')],
      myEmployeeId: 'E1',
      myApproverId: 'me@x',
      readIds: const {},
    );
    expect(list.where((n) => n.kind == NotificationKind.approval), hasLength(1));
  });
}
