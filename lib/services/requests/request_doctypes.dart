import '../../models/hr_request.dart';
import '../core/frappe_values.dart';

/// How one app [RequestCategory] maps to its Frappe DocType.
class RequestDoctype {
  final RequestCategory category;
  final String doctype;
  final String approverField;
  final String fromDateField; // date the request is "for" (sort + display)
  final List<String> fields;

  /// Leave & Permission use approve_reject_permDoc; Punch & Comp Off set {status, docstatus: 1}.
  final bool approvedByMethod;

  const RequestDoctype._(
    this.category,
    this.doctype,
    this.approverField,
    this.fromDateField,
    this.fields, {
    required this.approvedByMethod,
  });

  static const _common = ['name', 'employee', 'employee_name', 'status', 'docstatus',
      'posting_date', 'department'];

  static const leave = RequestDoctype._(
    RequestCategory.leave, 'Leave Application', 'leave_approver', 'from_date',
    [..._common, 'leave_type', 'from_date', 'to_date', 'half_day', 'half_day_date',
      'description', 'leave_approver', 'leave_approver_name', 'company'],
    approvedByMethod: true,
  );
  static const permission = RequestDoctype._(
    RequestCategory.permission, 'Essdee Permission Application', 'permission_approver',
    'start_date',
    [..._common, 'permission_type', 'start_date', 'end_date', 'start_time', 'end_time',
      'purpose', 'permission_approver'],
    approvedByMethod: true,
  );
  static const missPunch = RequestDoctype._(
    RequestCategory.missPunch, 'Essdee Punch Request', 'punch_approver', 'date_of_miss_punch',
    [..._common, 'date_of_miss_punch', 'punch_time', 'missed_time', 'reason',
      'punch_approver', 'punch_approver_name'],
    approvedByMethod: false,
  );
  static const compOff = RequestDoctype._(
    RequestCategory.compOff, 'Essdee Compensatory Request', 'compensatory_approver',
    'compensation_date',
    [..._common, 'worked_date', 'compensation_date', 'start_time', 'end_time', 'reason',
      'compensatory_approver', 'compensatory_approver_name'],
    approvedByMethod: false,
  );

  static const all = [leave, permission, missPunch, compOff];

  static RequestDoctype of(RequestCategory category) =>
      all.firstWhere((d) => d.category == category);

  /// Returns null for documents the app should not show (cancelled drafts).
  HrRequest? fromFrappe(Map<String, dynamic> row, String? Function(String userId) approverName) {
    final status = _status(row['status'] as String?);
    if (status == null) return null;
    // approve_reject_permDoc cancels rejected Leave/Permission docs (docstatus 2), so hide only non-rejected ones.
    if (row['docstatus'] == 2 && status != RequestStatus.rejected) return null;

    final approverId = row[approverField] as String? ?? '';
    final approver =
        approverName(approverId) ?? row['${approverField}_name'] as String? ?? approverId;
    final (id, from) = (row['name'], parseFrappeDate(row[fromDateField]));
    if (id is! String || from == null) return null; // broken row: skip it, keep the list
    return HrRequest(
      id: id,
      category: category,
      employee: row['employee_name'] as String? ?? row['employee'] as String? ?? '',
      employeeId: row['employee'] as String? ?? '',
      status: status,
      fromDate: from,
      type: row['leave_type'] as String? ?? row['permission_type'] as String? ?? '',
      toDate: parseFrappeDate(row['to_date'] ?? row['end_date']) ??
          (category == RequestCategory.leave || category == RequestCategory.permission ? from : null),
      halfDay: row['half_day'] == 1,
      halfDayDate: parseFrappeDate(row['half_day_date']),
      startTime: hhmm(row['start_time']),
      endTime: hhmm(row['end_time']),
      punchTime: hhmm(row['punch_time']),
      missedPunch: row['missed_time'] == 'Out Time' ? 'Check Out' : 'Check In',
      workedDate: parseFrappeDate(row['worked_date']),
      reason: row['description'] as String? ?? row['purpose'] as String? ?? row['reason'] as String? ?? '',
      approver: approver,
      approverId: approverId,
      approvedBy: status == RequestStatus.approved ? approver : null,
      postingDate: parseFrappeDate(row['posting_date']),
      company: row['company'] as String? ?? '',
      department: row['department'] as String? ?? '',
    );
  }

  Map<String, dynamic> toFrappe(HrRequest r, {required String employeeId, required String approverId}) {
    final common = {'employee': employeeId, approverField: approverId};
    return switch (category) {
      RequestCategory.leave => {
          ...common,
          'leave_type': r.type,
          'from_date': frappeDate(r.fromDate),
          'to_date': frappeDate(r.toDate ?? r.fromDate),
          'half_day': r.halfDay ? 1 : 0,
          'half_day_date': r.halfDay ? frappeDate(r.halfDayDate ?? r.fromDate) : null,
          'description': r.reason,
        },
      RequestCategory.permission => {
          ...common,
          'permission_type': r.type,
          'posting_date': frappeDate(DateTime.now()),
          'start_date': frappeDate(r.fromDate),
          'end_date': frappeDate(r.toDate ?? r.fromDate),
          'start_time': _frappeTime(r.startTime),
          'end_time': _frappeTime(r.endTime),
          'purpose': r.reason,
        },
      RequestCategory.missPunch => {
          ...common,
          'date_of_miss_punch': frappeDate(r.fromDate),
          'punch_time': _frappeTime(r.punchTime),
          'missed_time': r.missedPunch == 'Check Out' ? 'Out Time' : 'In Time',
          'reason': r.reason,
        },
      RequestCategory.compOff => {
          ...common,
          'worked_date': frappeDate(r.workedDate),
          'compensation_date': frappeDate(r.fromDate),
          'start_time': _frappeTime(r.startTime),
          'end_time': _frappeTime(r.endTime),
          'reason': r.reason,
        },
    };
  }

  static RequestStatus? _status(String? status) => switch (status) {
        'Open' || 'Draft' => RequestStatus.pending,
        'Approved' => RequestStatus.approved,
        'Rejected' => RequestStatus.rejected,
        _ => null, // "Cancelled" -> not shown
      };
}

String? _frappeTime(String? time) => time == null ? null : '$time:00';
