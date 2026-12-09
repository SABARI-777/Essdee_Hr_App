import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../models/attendance_log.dart';
import '../../models/employee.dart';
import '../../models/evaluation.dart';
import '../../models/hr_request.dart';
import 'hr_storage.dart';

/// Sample-data state for tests and runs without API_BASE_URL; saved on the device when [HrStorage] is set.
class SampleData {
  static const fakeDelay = Duration(milliseconds: 150);

  static const company = 'Essdee Knitting Mills Private Limited';
  static const department = 'Software Development - EKMPL';
  static const manager = 'MICHAEL BROWN';

  /// The real today. The samples were written for 20 Nov 2026 and move with it in whole
  /// weeks, so they stay recent and Sundays stay Sundays. Tests pin it (flutter_test_config.dart).
  static DateTime today = DateTime.now();

  static int get _shiftDays {
    final days = DateTime.utc(today.year, today.month, today.day).difference(DateTime.utc(2026, 11, 20)).inDays;
    return (days / 7).floor() * 7;
  }

  /// A sample date, written as in 2026 and moved to near [today].
  static DateTime date(int month, int day, [int hour = 0, int minute = 0]) =>
      DateTime(2026, month, day + _shiftDays, hour, minute);

  static final sampleEmployee = Employee(
    id: 'EE-00237',
    userId: 'john@example.com', // sampleUserId('JOHN')
    name: 'JOHN',
    designation: 'Intern',
    lastPunch: date(10, 21, 13, 50),
    company: company,
    department: department,
    reportingManager: manager,
    workLocation: 'Company office',
    dateOfJoining: date(10, 1),
    hasTeam: true, // the sample has team requests waiting for me
  );

  static String sampleEmployeeId(String name) => name == 'JOHN' ? 'EE-00237' : 'EMP-$name';
  static String sampleUserId(String name) => '${name.toLowerCase().replaceAll(' ', '.')}@example.com';

  static const _kRequests = 'essdee_hr.requests.v4'; // v4: demo requests follow the clash rules
  static const _kReadNotifications = 'essdee_hr.read_notifications';
  static const _kEvaluation = 'essdee_hr.evaluation';

  final HrStorage? _storage;

  Employee me = sampleEmployee;
  List<HrRequest> requests = _buildSampleRequests();
  final Set<String> readNotificationIds = {};
  Evaluation evaluation = Evaluation(formId: sampleEmployee.id);

  SampleData({this._storage}) {
    _load();
  }

  String get myUserId => sampleUserId(me.name);

  /// Broken saved data keeps the samples so startup never crashes.
  void _load() {
    final storage = _storage;
    if (storage == null) return;
    try {
      final savedRequests = storage.read(_kRequests);
      if (savedRequests != null) {
        final saved = [
          for (final j in jsonDecode(savedRequests) as List) HrRequest.fromJson(j as Map<String, dynamic>),
        ];
        final savedIds = {for (final r in saved) r.id};
        requests = [...saved, ..._buildSampleRequests().where((r) => !savedIds.contains(r.id))];
      }
      final read = storage.read(_kReadNotifications);
      if (read != null) readNotificationIds.addAll((jsonDecode(read) as List).cast<String>());
      final savedEvaluation = storage.read(_kEvaluation);
      if (savedEvaluation != null) {
        evaluation = Evaluation.fromJson(jsonDecode(savedEvaluation) as Map<String, dynamic>);
      }
    } catch (e) {
      debugPrint('Saved data could not be read, using samples: $e');
      me = sampleEmployee;
      requests = _buildSampleRequests();
      readNotificationIds.clear();
      evaluation = Evaluation(formId: sampleEmployee.id);
    }
  }

  /// A failed write is only logged: it loses the change after a restart, nothing more.
  Future<void> save() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      await storage.write(_kRequests, jsonEncode([for (final r in requests) r.toJson()]));
      await storage.write(_kReadNotifications, jsonEncode(readNotificationIds.toList()));
      await storage.write(_kEvaluation, jsonEncode(evaluation.toJson()));
    } catch (e) {
      debugPrint('Could not save data on this device: $e');
    }
  }

  static DateTime _oct(int day) => date(10, day);
  static DateTime _sep(int day) => date(9, day);

  static HrRequest _req(
    String id,
    RequestCategory category, {
    String employee = 'JOHN',
    String approver = manager,
    String type = '',
    RequestStatus status = RequestStatus.pending,
    required DateTime from,
    DateTime? to,
    bool halfDay = false,
    String? start,
    String? end,
    String? punch,
    String missed = 'Check In',
    DateTime? worked,
    String reason = 'Personal reasons.',
    DateTime? posted,
  }) =>
      HrRequest(
        id: id,
        category: category,
        employee: employee,
        employeeId: sampleEmployeeId(employee),
        approver: approver,
        approverId: sampleUserId(approver),
        approvedBy: status == RequestStatus.approved ? approver : null,
        type: type,
        status: status,
        fromDate: from,
        toDate: category == RequestCategory.leave || category == RequestCategory.permission ? (to ?? from) : null,
        halfDay: halfDay,
        halfDayDate: halfDay ? from : null,
        startTime: start,
        endTime: end,
        punchTime: punch,
        missedPunch: missed,
        workedDate: worked,
        reason: reason,
        postingDate: posted ?? _oct(21),
        company: company,
        department: department,
      );

  static List<HrRequest> _buildSampleRequests() {
    const leave = RequestCategory.leave;
    const permission = RequestCategory.permission;
    const missPunch = RequestCategory.missPunch;
    const compOff = RequestCategory.compOff;
    const team = ['EMMA', 'MAX', 'OLIVIA', 'SOPHIA', 'DAVID'];
    const reasons = ['Family appointment.', 'Personal work.',
        'Medical appointment.', 'Travel arrangements.', 'Schedule adjustment.'];

    return [
      _req('L101', leave, type: 'Casual Leave', from: _oct(22),
          reason: 'Family commitments.'),
      _req('L102', leave, type: 'Leave Without Pay', from: _oct(26), halfDay: true,
          reason: 'Personal appointment.'),
      _req('L103', leave, type: 'Sick Leave', from: _oct(27), to: _oct(29),
          reason: 'Fever.'),
      _req('L104', leave, type: 'Privilege Leave', from: _oct(30), to: _oct(31),
          reason: 'Family function.'),
      _req('P101', permission, type: 'Personal Permission', from: _oct(23),
          start: '14:00', end: '15:00', reason: 'Bank appointment.'),
      _req('M101', missPunch, from: _oct(24), punch: '18:05', missed: 'Check Out',
          reason: 'Forgot to punch out.'),
      _req('C101', compOff, from: _oct(28), worked: _oct(18), start: '09:00',
          end: '18:00', reason: 'Compensatory leave for holiday work.'),

      _req('LR1', leave, type: 'Leave Without Pay', from: _sep(16),
          status: RequestStatus.approved, posted: _sep(15)),
      _req('LR2', leave, type: 'Casual Leave', from: _sep(10),
          status: RequestStatus.rejected, posted: _sep(9)),
      _req('LR3', leave, type: 'Sick Leave', from: _sep(17), halfDay: true,
          status: RequestStatus.approved, posted: _sep(17)),
      _req('LR4', leave, type: 'Privilege Leave', from: _sep(3), to: _sep(4),
          status: RequestStatus.approved, posted: _sep(1)),
      _req('PR1', permission, type: 'On Duty', from: _sep(12),
          start: '10:00', end: '11:00', status: RequestStatus.approved,
          posted: _sep(11)),
      _req('MR1', missPunch, from: _sep(8), punch: '09:05',
          status: RequestStatus.rejected, posted: _sep(9)),
      _req('CR1', compOff, from: _sep(20), worked: _sep(7), start: '09:00',
          end: '18:00', status: RequestStatus.approved, posted: _sep(18)),

      for (var i = 0; i < 4; i++)
        _req('LA$i', leave, employee: team[i], approver: 'JOHN',
            type: leaveTypes[i], from: _oct(22 + i), reason: reasons[i]),
      _req('PA0', permission, employee: 'DAVID', approver: 'JOHN',
          type: 'Personal Permission', from: _oct(23), start: '11:00',
          end: '12:00', reason: reasons[1]),
      _req('MA0', missPunch, employee: 'SOPHIA', approver: 'JOHN',
          from: _oct(24), punch: '09:30', reason: reasons[4]),
      _req('CA0', compOff, employee: 'MAX', approver: 'JOHN', from: _oct(29),
          worked: _oct(18), start: '09:00', end: '18:00', reason: reasons[3]),

      for (final category in RequestCategory.values)
        for (var i = 0; i < 5; i++)
          _req('${category.name.toUpperCase()}_DONE_$i', category,
              employee: team[i],
              approver: 'JOHN',
              status: i.isEven ? RequestStatus.approved : RequestStatus.rejected,
              type: category == leave
                  ? leaveTypes[i % 4]
                  : category == permission
                      ? permissionTypes[i % 2]
                      : '',
              // Own days per kind, so nobody's leave, permission and miss punch clash (findConflict).
              from: switch (category) {
                RequestCategory.permission => _oct(15 + i),
                RequestCategory.missPunch => _oct(20 + i),
                _ => _oct(5 + i * 2),
              },
              to: switch (category) {
                RequestCategory.permission => _oct(15 + i),
                RequestCategory.missPunch => null,
                _ => _oct(6 + i * 2),
              },
              start: '09:00',
              end: '10:00',
              punch: '09:15',
              missed: i.isOdd ? 'Check Out' : 'Check In',
              worked: category == compOff ? _oct(1 + i) : null,
              reason: reasons[i],
              posted: _oct(3 + i)),
    ];
  }

  static DateTime _nov(int day) => date(11, day);

  static AttendanceLog _p(DateTime d, String inT, String outT,
          [String note = 'Regular shift']) =>
      AttendanceLog(date: d, status: AttendanceStatus.present,
          checkIn: inT, checkOut: outT, note: note);
  static AttendanceLog _hd(DateTime d) => AttendanceLog(date: d,
      status: AttendanceStatus.halfDay, checkIn: '09:13', checkOut: '13:17',
      note: 'Half day');
  static AttendanceLog _a(DateTime d, [String note = 'Marked absent']) =>
      AttendanceLog(date: d, status: AttendanceStatus.absent, note: note);
  static AttendanceLog _h(DateTime d, [String note = 'Company holiday']) =>
      AttendanceLog(date: d, status: AttendanceStatus.holiday, note: note);

  static final List<AttendanceLog> attendance = [
    _p(_oct(1), '09:13', '19:17'), _h(_oct(2), 'Company-declared holiday'),
    _a(_oct(3)), _a(_oct(4), 'Sunday'), _p(_oct(5), '09:13', '19:17'),
    _p(_oct(6), '09:13', '19:17'), _p(_oct(7), '09:13', '19:17'),
    _hd(_oct(8)), _p(_oct(9), '09:13', '19:17'), _a(_oct(10)),
    _a(_oct(11), 'Sunday'), _p(_oct(12), '09:13', '19:17'),
    _p(_oct(13), '09:13', '19:17'), _p(_oct(14), '09:13', '19:17'),
    _hd(_oct(15)), _p(_oct(16), '09:13', '19:17'), _a(_oct(17)),
    _h(_oct(18), 'Company-declared holiday'), _p(_oct(19), '09:13', '19:17'),
    _p(_oct(20), '09:13', '19:17'), _p(_oct(21), '09:10', '13:50'),
    _hd(_oct(22)), _p(_oct(23), '09:05', '18:02'), _p(_oct(24), '09:11', '18:00'),
    _a(_oct(25), 'Sunday'), _hd(_oct(26)), _p(_oct(27), '09:02', '18:06'),
    _p(_oct(28), '09:00', '18:01'), _p(_oct(29), '09:07', '18:04'),
    _p(_oct(30), '09:03', '18:00'), _p(_oct(31), '09:20', '17:55', 'Saturday shift'),

    _a(_nov(1), 'Uninformed absence'),
    _p(_nov(2), '09:15', '18:10'), _p(_nov(3), '09:05', '18:00'),
    _p(_nov(4), '09:12', '18:05'), _p(_nov(5), '09:00', '18:15'),
    _p(_nov(6), '09:10', '18:02'), _p(_nov(7), '09:20', '17:55', 'Saturday shift'),
    _a(_nov(8), 'Leave not approved'), _p(_nov(9), '09:08', '18:04'),
    _p(_nov(10), '09:02', '18:12', 'On-time check-in'),
    _h(_nov(11)), _p(_nov(12), '09:14', '18:08'), _p(_nov(13), '09:06', '18:01'),
    _p(_nov(14), '09:11', '18:00'), _a(_nov(15)), _p(_nov(16), '09:04', '18:07'),
    _p(_nov(17), '09:09', '18:03'), _p(_nov(18), '09:01', '18:11'),
  ];
}
