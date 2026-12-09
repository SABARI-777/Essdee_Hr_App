import 'package:essdee_hr/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

HrRequest leave(String id, DateTime from, [DateTime? to, DateTime? halfDay]) => HrRequest(
    id: id, category: RequestCategory.leave, employee: 'JOHN', employeeId: 'E1', fromDate: from, toDate: to ?? from,
    halfDay: halfDay != null, halfDayDate: halfDay);

HrRequest permission(String id, DateTime day, String start, String end, {String type = 'On Duty'}) => HrRequest(
    id: id, category: RequestCategory.permission, employee: 'JOHN', employeeId: 'E1', fromDate: day, toDate: day,
    type: type, startTime: start, endTime: end);

HrRequest punch(String id, DateTime day, String time) => HrRequest(
    id: id, category: RequestCategory.missPunch, employee: 'JOHN', employeeId: 'E1', fromDate: day, punchTime: time);

void main() {
  final dec12 = DateTime(2026, 12, 12);
  final dec13 = DateTime(2026, 12, 13);

  group('rule 1: on a leave day', () {
    final onLeave = [leave('L1', dec12, dec13)];

    test('no permission', () {
      expect(findConflict(permission('new', dec13, '10:00', '11:00'), onLeave), 'You are on leave on 13/12/2026.');
    });

    test('no miss punch', () {
      expect(findConflict(punch('new', dec12, '09:00'), onLeave), 'You are on leave on 12/12/2026.');
    });

    test('a half-day leave still allows a permission or miss punch that day', () {
      final half = [leave('L1', dec12, dec12, dec12)];
      expect(findConflict(permission('new', dec12, '15:00', '16:00'), half), isNull);
      expect(findConflict(punch('new', dec12, '18:00'), half), isNull);
    });

    test('a new leave over an existing permission or miss punch is refused too', () {
      expect(findConflict(leave('new', dec12, dec13), [permission('P1', dec13, '10:00', '11:00')]),
          'You have a permission on 13/12/2026. Delete it first or choose other dates.');
      expect(findConflict(leave('new', dec12, dec13), [punch('M1', dec12, '09:00')]),
          'You have a miss punch request on 12/12/2026. Delete it first or choose other dates.');
    });

    test('a rejected leave does not count', () {
      final rejected = [leave('L1', dec12).copyWith(status: RequestStatus.rejected)];
      expect(findConflict(punch('new', dec12, '09:00'), rejected), isNull);
    });
  });

  group('rule 2: permissions a day', () {
    test('only one Personal Permission a day', () {
      final existing = [permission('P1', dec12, '09:00', '10:00', type: personalPermission)];
      expect(findConflict(permission('new', dec12, '15:00', '16:00', type: personalPermission), existing),
          'Only one Personal Permission is allowed a day. You already have one on 12/12/2026.');
      expect(findConflict(permission('new', dec13, '15:00', '16:00', type: personalPermission), existing), isNull);
    });

    test('On Duty any number of times, also next to a Personal Permission', () {
      final existing = [
        permission('P1', dec12, '09:00', '10:00', type: personalPermission),
        permission('P2', dec12, '10:00', '11:00'),
      ];
      expect(findConflict(permission('new', dec12, '14:00', '15:00'), existing), isNull);
    });
  });

  group('rule 3: no overlaps', () {
    test('leaves', () {
      expect(findConflict(leave('new', dec13, DateTime(2026, 12, 15)), [leave('L1', dec12, dec13)]),
          'You already have a leave on 13/12/2026.');
      expect(findConflict(leave('new', DateTime(2026, 12, 14)), [leave('L1', dec12, dec13)]), isNull);
    });

    test('permissions in time: 12-4 and 3-7 overlap, 12-3 and 3-7 only touch', () {
      final existing = [permission('P1', dec12, '12:00', '16:00')];
      expect(findConflict(permission('new', dec12, '15:00', '19:00'), existing),
          'This overlaps your permission on 12/12/2026, 12:00 PM–04:00 PM.');
      expect(findConflict(permission('new', dec12, '16:00', '19:00'), existing), isNull);
      expect(findConflict(permission('new', dec13, '15:00', '19:00'), existing), isNull); // another day
    });

    test('a miss punch inside a permission, either way round', () {
      final onPermission = [permission('P1', dec12, '12:00', '16:00')];
      expect(findConflict(punch('new', dec12, '13:30'), onPermission),
          'The punch time is inside your permission on 12/12/2026, 12:00 PM–04:00 PM.');
      expect(findConflict(punch('new', dec12, '16:00'), onPermission), isNull); // at its end
      expect(findConflict(permission('new', dec12, '12:00', '16:00'), [punch('M1', dec12, '13:30')]),
          'Your miss punch request on 12/12/2026 at 01:30 PM is inside this permission.');
    });

    test('editing a request is not compared with itself', () {
      final saved = permission('P1', dec12, '12:00', '16:00');
      expect(findConflict(permission('P1', dec12, '12:00', '17:00'), [saved]), isNull);
    });
  });
}
