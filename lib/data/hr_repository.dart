import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/attendance_log.dart';
import '../models/employee.dart';
import '../models/evaluation.dart';
import '../models/hr_notification.dart';
import '../models/hr_request.dart';
import '../models/request_history_query.dart';
import 'hr_storage.dart';
import 'notification_builder.dart';

/// SAMPLE-DATA version of the HR data source (used in tests and when the app
/// runs without API_BASE_URL). The real backend version is
/// [FrappeHrRepository] in data/frappe/, which `implements` this class, so
/// screens and providers don't know which one they are using.
///
/// When a [HrStorage] is given, changes (save, approve, mark read,
/// evaluation) are saved on the device and loaded again after a restart.
class HrRepository {
  // Fake network delay so we can see the loading state while developing.
  static const _fakeDelay = Duration(milliseconds: 150);

  static const company = 'Essdee Knitting Mills Private Limited';
  static const department = 'Software Development - EKMPL';
  static const _manager = 'SAKTHI KUMAR P';

  static final _sampleEmployee = Employee(
    id: 'EE-00237',
    name: 'SABARI',
    designation: 'Intern',
    lastPunch: DateTime(2026, 10, 21, 13, 50),
    company: company,
    department: department,
    reportingManager: _manager,
    workLocation: 'Company office',
    dateOfJoining: DateTime(2026, 10, 1),
  );

  /// Sample ids: in the real system people are told apart by their Employee
  /// id and User id, never by name.
  static String _sampleEmployeeId(String name) => name == 'SABARI' ? 'EE-00237' : 'EMP-$name';
  static String _sampleUserId(String name) => '${name.toLowerCase().replaceAll(' ', '.')}@example.com';
  String get _myUserId => _sampleUserId(_me.name);

  // Storage keys (v2: requests carry employee and approver ids)
  static const _kRequests = 'essdee_hr.requests.v2';
  static const _kReadNotifications = 'essdee_hr.read_notifications';
  static const _kEvaluation = 'essdee_hr.evaluation';

  final HrStorage? _storage; // null -> nothing is saved (tests)

  // Each repository object gets its own copy, so tests start fresh.
  Employee _me = _sampleEmployee;
  List<HrRequest> _requests = _buildSampleRequests();
  final Set<String> _readNotificationIds = {};
  Evaluation _evaluation = Evaluation(formId: _sampleEmployee.id);

  HrRepository({this._storage}) {
    _load();
  }

  /// Read saved data. Broken data -> keep the samples (never crash on start).
  void _load() {
    final storage = _storage;
    if (storage == null) return;
    try {
      final requests = storage.read(_kRequests);
      if (requests != null) {
        final saved = [
          for (final j in jsonDecode(requests) as List)
            HrRequest.fromJson(j as Map<String, dynamic>),
        ];
        // Like the HTML: keep saved records, add samples that are missing.
        final savedIds = {for (final r in saved) r.id};
        _requests = [
          ...saved,
          ..._buildSampleRequests().where((r) => !savedIds.contains(r.id)),
        ];
      }
      final read = storage.read(_kReadNotifications);
      if (read != null) {
        _readNotificationIds.addAll((jsonDecode(read) as List).cast<String>());
      }
      final evaluation = storage.read(_kEvaluation);
      if (evaluation != null) {
        _evaluation =
            Evaluation.fromJson(jsonDecode(evaluation) as Map<String, dynamic>);
      }
    } catch (e) {
      debugPrint('Saved data could not be read, using samples: $e');
      _me = _sampleEmployee;
      _requests = _buildSampleRequests();
      _readNotificationIds.clear();
      _evaluation = Evaluation(formId: _sampleEmployee.id);
    }
  }

  /// Write everything back. A failed write only loses the change after a
  /// restart, so it is logged instead of shown as an error.
  Future<void> _save() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      await storage.write(_kRequests, jsonEncode([for (final r in _requests) r.toJson()]));
      await storage.write(_kReadNotifications, jsonEncode(_readNotificationIds.toList()));
      await storage.write(_kEvaluation, jsonEncode(_evaluation.toJson()));
    } catch (e) {
      debugPrint('Could not save data on this device: $e');
    }
  }

  Future<Employee> fetchCurrentEmployee() async {
    await Future.delayed(_fakeDelay);
    return _me;
  }

  /// People who can approve requests (the employee can't pick themselves).
  /// Frappe equivalent: leave approvers configured on the Employee/Department.
  Future<List<String>> fetchApprovers() async {
    await Future.delayed(_fakeDelay);
    return const [_manager, 'PRIYA', 'ARUN', 'DIVYA'];
  }

  /// Leave types the employee can apply for (dropdown on the leave form).
  Future<List<String>> fetchLeaveTypes() async {
    await Future.delayed(_fakeDelay);
    return leaveTypes;
  }

  // ---------------- Requests ----------------

  /// Requests created by the logged-in employee.
  /// Frappe equivalent: GET /api/resource/Leave Application?filters=[["employee","=",...]]
  Future<List<HrRequest>> fetchMyRequests() async {
    await Future.delayed(_fakeDelay);
    return _requests.where((r) => r.employeeId == _me.id).toList();
  }

  /// Other employees' requests where I am the approver
  /// (pending ones need my review; approved/rejected ones I already reviewed).
  Future<List<HrRequest>> fetchTeamRequests() async {
    await Future.delayed(_fakeDelay);
    return _requests
        .where((r) => r.employeeId != _me.id && r.approverId == _myUserId)
        .toList();
  }

  /// One page of finished (approved / rejected) requests, newest first.
  /// Frappe equivalent: `/api/resource/<DocType>` with limit_start / limit_page_length.
  Future<PageResult<HrRequest>> fetchRequestHistory(
    RequestHistoryQuery query, {
    required int start,
    required int limit,
  }) async {
    await Future.delayed(_fakeDelay);
    final matches = _requests.where((r) => _inHistory(r, query)).toList()
      ..sort((a, b) => b.fromDate.compareTo(a.fromDate));
    final end = min(start + limit, matches.length);
    return PageResult(
      items: matches.sublist(min(start, end), end),
      nextStart: end,
      hasMore: end < matches.length,
    );
  }

  bool _inHistory(HrRequest r, RequestHistoryQuery q) {
    final isMine = r.employeeId == _me.id;
    final inSource = q.source == RequestHistorySource.mine ? isMine : !isMine && r.approverId == _myUserId;
    if (!inSource || r.category != q.category || !r.status.isFinal) return false;
    if (q.status != null && r.status != q.status) return false;
    if (q.employeeName != null && r.employee != q.employeeName) return false;
    return (q.from == null || !r.fromDate.isBefore(q.from!)) &&
        (q.to == null || !r.fromDate.isAfter(q.to!));
  }

  /// Create (new id) or update (existing id) one of my requests.
  Future<HrRequest> saveRequest(HrRequest request) async {
    await Future.delayed(_fakeDelay);
    final index = _requests.indexWhere((r) => r.id == request.id);
    if (index >= 0) {
      _requests[index] = request;
    } else {
      _requests.insert(0, request);
    }
    await _save();
    return request;
  }

  /// Approve or reject a request that is waiting for me.
  Future<void> reviewRequest(String id, RequestStatus decision) async {
    await Future.delayed(_fakeDelay);
    final index = _requests.indexWhere((r) => r.id == id);
    if (index < 0) throw StateError('Request $id not found');
    _requests[index] = _requests[index].copyWith(
      status: decision,
      approvedBy: decision == RequestStatus.approved ? _me.name : null,
    );
    // The "needs your approval" notification is done now.
    _readNotificationIds.add('approval:$id');
    await _save();
  }

  // ---------------- Notifications ----------------

  /// Built from the requests (like the HTML's sync()):
  /// - pending requests waiting for me -> "approval"
  /// - my approved / rejected requests -> "update"
  /// - one "evaluation" notification for the published form
  Future<List<HrNotification>> fetchNotifications() async {
    await Future.delayed(_fakeDelay);
    return _buildNotifications();
  }

  Future<int> fetchUnreadNotificationCount() async {
    await Future.delayed(_fakeDelay);
    return _buildNotifications().where((n) => !n.read).length;
  }

  Future<void> markNotificationRead(String id) async {
    await Future.delayed(_fakeDelay);
    _readNotificationIds.add(id);
    await _save();
  }

  Future<void> markAllNotificationsRead() async {
    await Future.delayed(_fakeDelay);
    _readNotificationIds.addAll(_buildNotifications().map((n) => n.id));
    await _save();
  }

  List<HrNotification> _buildNotifications() {
    final evalId = 'evaluation:${_me.id}';
    return buildNotifications(
      requests: _requests,
      myEmployeeId: _me.id,
      myApproverId: _myUserId,
      readIds: _readNotificationIds,
      extra: [
        HrNotification(
          id: evalId,
          kind: NotificationKind.evaluation,
          createdAt: DateTime(2026, 10, 22),
          read: _readNotificationIds.contains(evalId),
        ),
      ],
    );
  }

  /// Forget the logged-in user's cached data (called on logout).
  /// Sample data has no session, so nothing to clear here.
  void clearSession() {}

  // ---------------- Evaluation ----------------

  Future<Evaluation> fetchEvaluation() async {
    await Future.delayed(_fakeDelay);
    return _evaluation;
  }

  Future<void> saveEvaluation(Evaluation evaluation) async {
    await Future.delayed(_fakeDelay);
    _evaluation = evaluation;
    await _save();
  }

  // ---------------- Attendance ----------------

  /// Attendance records for one month (only days that have a record).
  /// Frappe equivalent: GET /api/resource/Attendance?filters=[["employee","=",...],
  ///   ["attendance_date","between",[first, last]]] + the employee's Holiday List.
  Future<List<AttendanceLog>> fetchAttendance({
    required int year,
    required int month,
  }) async {
    await Future.delayed(_fakeDelay);
    return _sampleAttendance
        .where((log) => log.date.year == year && log.date.month == month)
        .toList();
  }

  // ---------------- Sample requests ----------------
  static DateTime _oct(int day) => DateTime(2026, 10, day);
  static DateTime _sep(int day) => DateTime(2026, 9, day);

  static HrRequest _req(
    String id,
    RequestCategory category, {
    String employee = 'SABARI',
    String approver = _manager,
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
        employeeId: _sampleEmployeeId(employee),
        approver: approver,
        approverId: _sampleUserId(approver),
        approvedBy: status == RequestStatus.approved ? approver : null,
        type: type,
        status: status,
        fromDate: from,
        toDate: category == RequestCategory.leave ||
                category == RequestCategory.permission
            ? (to ?? from)
            : null,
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
    const team = ['PRIYA', 'ARUN', 'DIVYA', 'MEENA', 'SURESH'];
    const reasons = ['Family appointment.', 'Personal work.',
        'Medical appointment.', 'Travel arrangements.', 'Schedule adjustment.'];

    return [
      // ---- My pending requests (shown as "Your Drafts" on home) ----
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

      // ---- My finished requests (Requests tab -> Recents) ----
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

      // ---- Team requests waiting for MY approval ----
      for (var i = 0; i < 4; i++)
        _req('LA$i', leave, employee: team[i], approver: 'SABARI',
            type: leaveTypes[i], from: _oct(22 + i), reason: reasons[i]),
      _req('PA0', permission, employee: 'SURESH', approver: 'SABARI',
          type: 'Personal Permission', from: _oct(23), start: '11:00',
          end: '12:00', reason: reasons[1]),
      _req('MA0', missPunch, employee: 'MEENA', approver: 'SABARI',
          from: _oct(24), punch: '09:30', reason: reasons[4]),
      _req('CA0', compOff, employee: 'ARUN', approver: 'SABARI', from: _oct(29),
          worked: _oct(18), start: '09:00', end: '18:00', reason: reasons[3]),

      // ---- Team requests I already approved / rejected ----
      for (final category in RequestCategory.values)
        for (var i = 0; i < 5; i++)
          _req('${category.name.toUpperCase()}_DONE_$i', category,
              employee: team[i],
              approver: 'SABARI',
              status: i.isEven ? RequestStatus.approved : RequestStatus.rejected,
              type: category == leave
                  ? leaveTypes[i % 4]
                  : category == permission
                      ? permissionTypes[i % 2]
                      : '',
              from: _oct(5 + i * 2),
              to: _oct(6 + i * 2),
              start: '09:00',
              end: '10:00',
              punch: '09:15',
              missed: i.isOdd ? 'Check Out' : 'Check In',
              worked: category == compOff ? _oct(1 + i) : null,
              reason: reasons[i],
              posted: _oct(3 + i)),
    ];
  }

  // ---------------- Sample attendance ----------------
  static DateTime _nov(int day) => DateTime(2026, 11, day);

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

  static final List<AttendanceLog> _sampleAttendance = [
    // October 2026 (same pattern as essdee_hr.html)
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

    // November 2026 (from the attendance.dart prototype)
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