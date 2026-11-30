import 'dart:convert';

import 'package:dio/dio.dart' show MultipartFile;
import 'package:flutter/foundation.dart';

import '../../models/attendance_log.dart';
import '../../models/employee.dart';
import '../../models/evaluation.dart';
import '../../models/hr_notification.dart';
import '../../models/hr_request.dart';
import '../../models/request_history_query.dart';
import '../api/api_client.dart';
import '../hr_repository.dart';
import '../hr_storage.dart';
import '../notification_builder.dart';
import 'request_doctypes.dart';

/// Who is logged in. Loaded once per login from hrms.api.get_current_employee_info.
class _Session {
  final String employeeId; // Employee.name, e.g. "HR-EMP-00012"
  final String userId; // User.name, e.g. "emp+9876543210@essdee.fit"
  final String name; // Employee.employee_name, shown in the UI
  const _Session(this.employeeId, this.userId, this.name);
}

/// REAL backend version of [HrRepository] (Frappe + hrms + essdee_attendance).
/// Same public methods, so providers / screens don't change.
class FrappeHrRepository implements HrRepository {
  final ApiClient _api;
  final HrStorage? _storage; // only for "notification read" ids (device side)

  FrappeHrRepository(this._api, {this._storage});

  // One list per user: another employee on the same phone starts fresh.
  static String _readNotificationsKey(String userId) => 'essdee_hr.frappe.read_notifications.$userId';

  _Session? _session;
  final Map<String, String> _approverNames = {}; // User id -> full name
  final Map<String, RequestDoctype> _doctypeById = {}; // request id -> doctype
  // A new request keeps its local id in the form until the save succeeds.
  // When the insert worked but a file upload failed, a retry must update
  // that document, not insert a second one.
  final Map<String, String> _savedIdByLocalId = {}; // local id -> Frappe name
  final Map<String, Set<String>> _uploadedFiles = {}; // Frappe name -> uploaded file keys
  List<Map<String, dynamic>> _questions = const []; // evaluation criteria rows
  List<Map<String, dynamic>>? _holidays;

  @override
  void clearSession() {
    _session = null;
    _approverNames.clear();
    _doctypeById.clear();
    _savedIdByLocalId.clear();
    _uploadedFiles.clear();
    _questions = const [];
    _holidays = null;
  }

  Future<_Session> _me() async {
    final cached = _session;
    if (cached != null) return cached;
    final info = await _api.get('hrms.api.get_current_employee_info') as Map<String, dynamic>?;
    final (employeeId, userId) = (info?['name'], info?['user_id']);
    if (employeeId is! String || userId is! String) {
      throw const ApiException('No active Employee is linked to this login');
    }
    return _session = _Session(employeeId, userId, info?['employee_name'] as String? ?? employeeId);
  }

  // ---------------- Employee ----------------

  @override
  Future<Employee> fetchCurrentEmployee() async {
    final me = await _me();
    final results = await Future.wait([
      _api.getDoc('Employee', me.employeeId),
      _api.getList('Employee Checkin',
          fields: ['time'], filters: [['employee', '=', me.employeeId]], orderBy: 'time desc', limit: 1),
      _loadApprovers(),
    ]);
    final doc = results[0] as Map<String, dynamic>;
    final checkins = results[1] as List<Map<String, dynamic>>;
    final image = doc['image'] as String?;
    return Employee(
      id: me.employeeId,
      name: me.name,
      designation: doc['designation'] as String? ?? '',
      lastPunch: checkins.isEmpty ? null : DateTime.parse(checkins.first['time'] as String),
      company: doc['company'] as String? ?? '',
      department: doc['department'] as String? ?? '',
      reportingManager: _approverNames[results[2]] ?? '',
      workLocation: doc['branch'] as String? ?? '',
      email: doc['company_email'] as String? ?? doc['personal_email'] as String?,
      phone: doc['cell_number'] as String?,
      emergencyContact: doc['emergency_phone_number'] as String?,
      dateOfJoining: DateTime.tryParse(doc['date_of_joining'] as String? ?? ''),
      photo: image == null || image.isEmpty ? null : await _downloadPhoto(image),
    );
  }

  /// A missing photo file should not break the whole profile.
  Future<Uint8List?> _downloadPhoto(String url) async {
    try {
      return await _api.download(url);
    } on ApiException catch (e) {
      debugPrint('Could not load profile photo $url: $e');
      return null;
    }
  }

  /// essdee_attendance.api.get_permission_approval_details -> department
  /// leave approvers. Returns the default approver's User id.
  Future<String?> _loadApprovers() async {
    final me = await _me();
    final details = await _api.get('essdee_attendance.api.get_permission_approval_details',
        {'employee': me.employeeId}) as Map<String, dynamic>;
    for (final a in (details['department_approvers'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      final id = a['name'];
      if (id is! String) continue;
      if (id == me.userId) continue; // nobody approves their own request
      final name = a['full_name'] as String? ?? id;
      // The UI works with names, so a name must point to ONE user. When it is
      // my own name or another approver's, add the user id to tell them apart.
      final isTaken = name == me.name ||
          _approverNames.entries.any((entry) => entry.key != id && entry.value == name);
      _approverNames[id] = isTaken ? '$name ($id)' : name;
    }
    return details['approver'] as String?;
  }

  /// The employee's default approver (from the server) comes first, so the
  /// form picks it.
  @override
  Future<List<String>> fetchApprovers() async {
    final defaultId = await _loadApprovers();
    final defaultName = _approverNames[defaultId];
    return [?defaultName, ..._approverNames.values.where((name) => name != defaultName)];
  }

  /// hrms.api.get_leave_types: leave types with an allocation for me today,
  /// plus "Leave Without Pay" types (those need no allocation).
  @override
  Future<List<String>> fetchLeaveTypes() async {
    final me = await _me();
    final types = await _api.get('hrms.api.get_leave_types',
        {'employee': me.employeeId, 'date': frappeDate(DateTime.now())}) as List;
    return types.cast<String>();
  }

  /// User id -> name shown in the UI (null when unknown).
  String? _approverName(String userId) =>
      userId == _session?.userId ? _session!.name : _approverNames[userId];

  String _approverId(String name) {
    for (final entry in _approverNames.entries) {
      if (entry.value == name) return entry.key;
    }
    throw ApiException('Unknown approver "$name"');
  }

  // ---------------- Requests ----------------

  /// Frappe rows -> requests, remembering each id's DocType for later
  /// update / approve calls.
  List<HrRequest> _parse(RequestDoctype type, List<dynamic> rows) {
    final requests = <HrRequest>[];
    for (final row in rows.cast<Map<String, dynamic>>()) {
      final request = type.fromFrappe(row, _approverName);
      if (request == null) continue;
      _doctypeById[request.id] = type;
      requests.add(request);
    }
    return requests;
  }

  /// Finished requests the overview lists (Home, Requests tab, notifications)
  /// load per DocType. The full history is paged by [fetchRequestHistory].
  static const _overviewHistoryLimit = 20;

  /// For all 4 DocTypes: every pending request of mine, plus my newest
  /// finished ones. `GET /api/resource/<DocType>?filters=[["employee","=",me],...]`
  @override
  Future<List<HrRequest>> fetchMyRequests() async {
    final me = await _me();
    if (_approverNames.isEmpty) await _loadApprovers();
    final lists = await Future.wait([
      for (final type in RequestDoctype.all) ...[
        _api.getList(type.doctype,
            fields: type.fields,
            filters: [['employee', '=', me.employeeId], ['status', 'in', ['Open', 'Draft']]],
            orderBy: '${type.fromDateField} desc'),
        _historyRows(me, type, RequestHistoryQuery(source: RequestHistorySource.mine, category: type.category),
            start: 0, limit: _overviewHistoryLimit),
      ],
    ]);
    // Two lists per DocType: pending, then finished.
    return [for (var i = 0; i < lists.length; i++) ..._parse(RequestDoctype.all[i ~/ 2], lists[i])];
  }

  /// One page of finished requests, newest first, filtered on the server.
  @override
  Future<PageResult<HrRequest>> fetchRequestHistory(
    RequestHistoryQuery query, {
    required int start,
    required int limit,
  }) async {
    final me = await _me();
    if (_approverNames.isEmpty) await _loadApprovers();
    final type = RequestDoctype.of(query.category);
    final rows = await _historyRows(me, type, query, start: start, limit: limit);
    return PageResult(
      items: _parse(type, rows),
      nextStart: start + rows.length,
      hasMore: rows.length == limit,
    );
  }

  Future<List<dynamic>> _historyRows(
    _Session me,
    RequestDoctype type,
    RequestHistoryQuery query, {
    required int start,
    required int limit,
  }) async {
    try {
      return await _api.getList(type.doctype,
          fields: type.fields,
          filters: _historyFilters(me, type, query),
          // name breaks ties, so rows never move between pages.
          orderBy: '${type.fromDateField} desc, name desc',
          start: start,
          limit: limit);
    } on ApiException catch (e) {
      // The Employee role may not have read access to others' documents.
      if (query.source != RequestHistorySource.reviewed || e.statusCode != 403) rethrow;
      debugPrint('No permission to list reviewed ${type.doctype}: $e');
      return const [];
    }
  }

  static List<List<Object?>> _historyFilters(_Session me, RequestDoctype type, RequestHistoryQuery q) => [
        if (q.source == RequestHistorySource.mine)
          ['employee', '=', me.employeeId]
        else ...[
          [type.approverField, '=', me.userId],
          ['employee', '!=', me.employeeId],
        ],
        ['status', 'in', [if (q.status == null) ...['Approved', 'Rejected'] else q.status!.label]],
        if (q.employeeName != null) ['employee_name', '=', q.employeeName],
        if (q.from != null) [type.fromDateField, '>=', frappeDate(q.from!)],
        if (q.to != null) [type.fromDateField, '<=', frappeDate(q.to!)],
      ];

  /// Pending: the backend's "for approval" methods.
  /// Reviewed (approved / rejected by me): the newest page of each DocType.
  @override
  Future<List<HrRequest>> fetchTeamRequests() async {
    final me = await _me();
    final results = await Future.wait([
      _api.get('hrms.api.get_leave_applications',
          {'employee': me.employeeId, 'approver_id': me.userId, 'for_approval': 1}),
      _api.get('essdee_attendance.api.get_permission_applications',
          {'employee': me.employeeId, 'approver_id': me.userId, 'for_approval': 1}),
      _api.get('essdee_attendance.api.get_miss_punch_requests', {'employee': me.employeeId, 'is_all': 1}),
      _api.get('essdee_attendance.api.get_compensation_requests',
          {'employee': me.employeeId, 'get_my_teams': 1}),
    ]);
    final pending = <HrRequest>[];
    for (var i = 0; i < results.length; i++) {
      final type = RequestDoctype.all[i];
      // Some methods don't return the approver column: it is me by definition.
      final rows = [for (final r in (results[i] as List).cast<Map<String, dynamic>>())
          {type.approverField: me.userId, ...r}];
      pending.addAll(_parse(type, rows));
    }
    final reviewed = await Future.wait([
      for (final type in RequestDoctype.all)
        _historyRows(me, type, RequestHistoryQuery(source: RequestHistorySource.reviewed, category: type.category),
                start: 0, limit: _overviewHistoryLimit)
            .then((rows) => _parse(type, rows)),
    ]);
    return [...pending, for (final list in reviewed) ...list];
  }

  /// New request (id not from the server) -> insert, otherwise update.
  /// Then upload the attached files that this document does not have yet.
  @override
  Future<HrRequest> saveRequest(HrRequest request) async {
    final me = await _me();
    if (_approverNames.isEmpty) await _loadApprovers();
    final id = _savedIdByLocalId[request.id] ?? request.id;
    final existing = _doctypeById[id];
    final type = existing ?? RequestDoctype.of(request.category);
    final values = type.toFrappe(request, employeeId: me.employeeId, approverId: _approverId(request.approver));
    final saved = existing == null ? await _api.insert(type.doctype, values) : await _api.update(type.doctype, id, values);
    final name = saved['name'] as String;
    _savedIdByLocalId[request.id] = name;
    _doctypeById[name] = type;
    await _uploadNewFiles(type, name, request.attachments);
    return _parse(type, [saved]).single;
  }

  Future<void> _uploadNewFiles(RequestDoctype type, String name, List<Attachment> attachments) async {
    final uploaded = _uploadedFiles.putIfAbsent(name, () => {});
    for (final file in attachments) {
      final path = file.path;
      final key = '${file.name}:${file.sizeBytes}';
      if (path == null || uploaded.contains(key)) continue; // web: no local path to upload from
      try {
        await _api.uploadFile(
            doctype: type.doctype, docname: name, file: await MultipartFile.fromFile(path, filename: file.name));
      } on ApiException catch (e) {
        throw ApiException(
          'The request was saved, but "${file.name}" could not be uploaded. Tap Save to try the upload again.',
          statusCode: e.statusCode,
          kind: e.kind,
        );
      }
      uploaded.add(key);
    }
  }

  @override
  Future<void> reviewRequest(String id, RequestStatus decision) async {
    final type = _doctypeById[id];
    if (type == null) throw StateError('Request $id not found');
    final status = decision == RequestStatus.approved ? 'Approved' : 'Rejected';
    if (type.approvedByMethod) {
      await _api.post('essdee_attendance.api.approve_reject_permDoc',
          {'doctype': type.doctype, 'docname': id, 'status': status});
    } else {
      await _api.update(type.doctype, id, {'status': status, 'docstatus': 1});
    }
    await markNotificationRead('approval:$id');
  }

  // ---------------- Notifications (built on the device) ----------------

  Future<Set<String>> _readIds() async {
    final me = await _me();
    return {...(jsonDecode(_storage?.read(_readNotificationsKey(me.userId)) ?? '[]') as List).cast<String>()};
  }

  Future<void> _saveReadIds(Iterable<String> ids) async {
    final me = await _me();
    await _storage?.write(_readNotificationsKey(me.userId), jsonEncode(ids.toSet().toList()));
  }

  @override
  Future<List<HrNotification>> fetchNotifications() async {
    final me = await _me();
    final results = await Future.wait([fetchMyRequests(), fetchTeamRequests(), fetchEvaluation()]);
    final evaluation = results[2] as Evaluation;
    final readIds = await _readIds();
    final evalId = 'evaluation:${evaluation.formId}';
    return buildNotifications(
      requests: [...results[0] as List<HrRequest>, ...results[1] as List<HrRequest>],
      myEmployeeId: me.employeeId,
      myApproverId: me.userId,
      readIds: readIds,
      extra: [
        if (evaluation.formId.isNotEmpty && !evaluation.isSubmitted)
          HrNotification(
            id: evalId,
            kind: NotificationKind.evaluation,
            createdAt: DateTime.now(),
            read: readIds.contains(evalId),
          ),
      ],
    );
  }

  @override
  Future<int> fetchUnreadNotificationCount() async =>
      (await fetchNotifications()).where((n) => !n.read).length;

  @override
  Future<void> markNotificationRead(String id) async => _saveReadIds({...await _readIds(), id});

  @override
  Future<void> markAllNotificationsRead() async {
    final ids = (await fetchNotifications()).map((n) => n.id);
    await _saveReadIds({...await _readIds(), ...ids});
  }

  // ---------------- Evaluation ----------------

  /// essdee_attendance.api.get_evaluation_forms -> the newest form assigned to me.
  @override
  Future<Evaluation> fetchEvaluation() async {
    final me = await _me();
    final forms = await _api.get('essdee_attendance.api.get_evaluation_forms',
        {'employee': me.employeeId}) as List;
    if (forms.isEmpty) return const Evaluation(formId: '');
    final form = forms.last as Map<String, dynamic>;
    _questions = (form['questions'] as List? ?? const []).cast<Map<String, dynamic>>();
    return Evaluation(
      formId: form['name'] as String? ?? '',
      status: form['status'] == 'Submitted' ? EvaluationStatus.submitted : EvaluationStatus.draft,
      ratings: {
        for (var i = 0; i < _questions.length; i++)
          if (_questions[i]['rating'] case final int rating when rating > 0) i: rating,
      },
      explanations: {
        for (var i = 0; i < _questions.length; i++)
          if (_questions[i]['explanation'] case final String text when text.isNotEmpty) i: text,
      },
      keyStrengths: form['key_strengths'] as String? ?? '',
      areasOfImprovement: form['areas_of_improvement'] as String? ?? '',
      feedback: form['feedback'] as String? ?? '',
      achievements: [
        for (final g in (form['goal_acheivements'] as List? ?? const []).cast<Map<String, dynamic>>())
          GoalAchievement(
            goal: g['goalkpi'] as String? ?? '',
            target: g['target'] as String? ?? '',
            achievement: g['acheivement'] as String? ?? '',
            status: g['statusapn'] as String? ?? '',
            remarks: g['remarks'] as String? ?? '',
          ),
      ],
      goals: [
        for (final g in (form['future_goals'] as List? ?? const []).cast<Map<String, dynamic>>())
          FutureGoal(
            area: g['goal_area'] as String? ?? '',
            description: g['description'] as String? ?? '',
            target: g['targetkpi'] as String? ?? '',
            timeline: g['timeline'] as String? ?? '',
            remarks: g['remarks'] as String? ?? '',
          ),
      ],
    );
  }

  /// essdee_attendance.api.update_evaluation_form (submit=1 when submitted).
  @override
  Future<void> saveEvaluation(Evaluation evaluation) async {
    if (evaluation.formId.isEmpty) throw const ApiException('No evaluation form is assigned to you');
    final topics = _questions.isNotEmpty
        ? _questions
        : [for (final (title, description) in evaluationTopics) {'criteria': title, 'description': description}];
    await _api.post('essdee_attendance.api.update_evaluation_form', {
      'doc_name': evaluation.formId,
      'answers': [
        for (var i = 0; i < topics.length; i++)
          {
            'criteria': topics[i]['criteria'],
            'description': topics[i]['description'],
            'rating': evaluation.ratings[i] ?? 0,
            'explanation': evaluation.explanations[i] ?? '',
          },
      ],
      'key_strengths': evaluation.keyStrengths,
      'area_of_improvement': evaluation.areasOfImprovement,
      'feedback': evaluation.feedback,
      'goals': [
        for (final a in evaluation.achievements)
          {'goalkpi': a.goal, 'target': a.target, 'acheivement': a.achievement,
            'statusapn': a.status, 'remarks': a.remarks},
      ],
      'future_goals': [
        for (final g in evaluation.goals)
          {'goal_area': g.area, 'description': g.description, 'targetkpi': g.target,
            'timeline': g.timeline, 'remarks': g.remarks},
      ],
      'submit': evaluation.isSubmitted ? 1 : 0,
    });
  }

  // ---------------- Attendance ----------------

  /// Submitted Attendance docs of the month + holidays from the Holiday List.
  @override
  Future<List<AttendanceLog>> fetchAttendance({required int year, required int month}) async {
    final me = await _me();
    final first = DateTime(year, month);
    final last = DateTime(year, month + 1, 0);
    final rows = await _api.getList('Attendance',
        fields: ['attendance_date', 'status', 'in_time', 'out_time', 'leave_type'],
        filters: [
          ['employee', '=', me.employeeId],
          ['docstatus', '=', 1],
          ['attendance_date', 'between', [frappeDate(first), frappeDate(last)]],
        ],
        limit: 31);
    final logs = {for (final log in rows.map(_attendanceLog).nonNulls) log.date.day: log};

    _holidays ??= (await _api.get('hrms.api.get_holidays_for_employee', {'employee': me.employeeId})
            as List)
        .cast<Map<String, dynamic>>();
    for (final h in _holidays!) {
      final date = parseFrappeDate(h['holiday_date']);
      if (date != null && date.year == year && date.month == month) {
        logs.putIfAbsent(date.day, () => AttendanceLog(
            date: date, status: AttendanceStatus.holiday, note: h['description'] as String?));
      }
    }
    return logs.values.toList();
  }

  /// null for a row without a usable date (skipped, the rest still shows).
  static AttendanceLog? _attendanceLog(Map<String, dynamic> row) {
    final date = parseFrappeDate(row['attendance_date']);
    if (date == null) return null;
    final status = row['status'] as String? ?? '';
    return AttendanceLog(
      date: date,
      status: switch (status) {
        'Present' || 'Work From Home' => AttendanceStatus.present,
        'Half Day' => AttendanceStatus.halfDay,
        _ => AttendanceStatus.absent, // Absent, On Leave
      },
      checkIn: hhmm(row['in_time']),
      checkOut: hhmm(row['out_time']),
      note: status == 'On Leave' ? 'On Leave (${row['leave_type'] ?? ''})' : status,
    );
  }
}
