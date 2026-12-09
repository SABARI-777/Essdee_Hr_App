import 'dart:typed_data';

import '../utils/formatters.dart';

enum RequestCategory {
  leave('Leave', 'Leaves', 'Leave Application', 'Leave'),
  permission('Permission', 'Permissions', 'Permission Application', 'Permission'),
  missPunch('Miss Punch', 'Miss Punch', 'Punch Request', 'Punch'),
  compOff('Comp Off', 'Comp Off', 'Comp Off Request', 'Compensatory');

  const RequestCategory(this.label, this.pluralLabel, this.formTitle, this.approverPrefix);
  final String label;
  final String pluralLabel;
  final String formTitle;
  final String approverPrefix; // "Leave" -> "Leave Approver Name"
}

enum RequestStatus {
  pending('Pending'),
  approved('Approved'),
  rejected('Rejected');

  const RequestStatus(this.label);
  final String label;

  bool get isFinal => this != RequestStatus.pending;
}

/// Sample leave types only; the real list comes from leaveTypesProvider.
const leaveTypes = ['Casual Leave', 'Sick Leave', 'Leave Without Pay', 'Privilege Leave'];
const personalPermission = 'Personal Permission'; // one a day; On Duty any number
const permissionTypes = [personalPermission, 'On Duty'];
const missedPunchOptions = ['Check In', 'Check Out'];

class Attachment {
  final String name;
  final int sizeBytes;
  final String? path; // local file path (null on web); used for upload later
  final Uint8List? bytes; // file content when there is no path (web); not saved to drafts
  final String? url; // set once the file is on the server

  const Attachment({required this.name, required this.sizeBytes, this.path, this.bytes, this.url});

  /// Frappe's default upload limit.
  static const maxUploadBytes = 10 * 1024 * 1024;

  bool get isTooLarge => sizeBytes > maxUploadBytes;

  bool get isUploaded => url != null;

  String get sizeLabel => sizeBytes < 1024 * 1024
      ? '${(sizeBytes / 1024).ceil()} KB'
      : '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  Map<String, dynamic> toJson() => {'name': name, 'size': sizeBytes, 'path': path, 'url': url};

  factory Attachment.fromJson(Map<String, dynamic> j) => Attachment(
        name: j['name'] as String,
        sizeBytes: j['size'] as int,
        path: j['path'] as String?,
        url: j['url'] as String?,
      );
}

// Dates are saved as "2026-10-22" (same format as Frappe Date fields).
String? _date(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}'
        '-${d.day.toString().padLeft(2, '0')}';
DateTime? _parseDate(Object? s) => s == null ? null : DateTime.parse(s as String);

class HrRequest {
  final String id;
  final RequestCategory category;
  final String employee;
  final String employeeId; // Frappe Employee id: compare people with this, never the name
  final String type;
  final RequestStatus status;
  final DateTime fromDate; // leave from / permission start / punch date / comp-off leave date
  final DateTime? toDate;
  final bool halfDay;
  final DateTime? halfDayDate;
  final String? startTime;
  final String? endTime;
  final String missedPunch;
  final String? punchTime; // "HH:mm" (miss punch only)
  final DateTime? workedDate; // comp off only
  final String reason;
  final String approver;
  final String approverId; // approver's User id
  final String? approvedBy;
  final DateTime? postingDate;
  final String company;
  final String department;
  final List<Attachment> attachments;

  const HrRequest({
    required this.id,
    required this.category,
    required this.employee,
    required this.employeeId,
    required this.fromDate,
    this.type = '',
    this.status = RequestStatus.pending,
    this.toDate,
    this.halfDay = false,
    this.halfDayDate,
    this.startTime,
    this.endTime,
    this.missedPunch = 'Check In',
    this.punchTime,
    this.workedDate,
    this.reason = '',
    this.approver = '',
    this.approverId = '',
    this.approvedBy,
    this.postingDate,
    this.company = '',
    this.department = '',
    this.attachments = const [],
  });

  String get title => type.isNotEmpty ? type : '${category.label} Request';

  double get totalDays => leaveDays(fromDate, toDate ?? fromDate, halfDay) ?? 0;

  String get subtitle {
    final date = formatShortDate(fromDate);
    switch (category) {
      case RequestCategory.leave:
        return '$date · ${formatDays(totalDays)}';
      case RequestCategory.permission:
        return '$date · ${formatTime(startTime)}–${formatTime(endTime)}';
      case RequestCategory.missPunch:
        return '$date · $missedPunch';
      case RequestCategory.compOff:
        return '$date · Compensatory off';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category.name,
        'employee': employee,
        'employee_id': employeeId,
        'type': type,
        'status': status.name,
        'from_date': _date(fromDate),
        'to_date': _date(toDate),
        'half_day': halfDay,
        'half_day_date': _date(halfDayDate),
        'start_time': startTime,
        'end_time': endTime,
        'missed_punch': missedPunch,
        'punch_time': punchTime,
        'worked_date': _date(workedDate),
        'reason': reason,
        'approver': approver,
        'approver_id': approverId,
        'approved_by': approvedBy,
        'posting_date': _date(postingDate),
        'company': company,
        'department': department,
        'attachments': [for (final a in attachments) a.toJson()],
      };

  factory HrRequest.fromJson(Map<String, dynamic> j) => HrRequest(
        id: j['id'] as String,
        category: RequestCategory.values.byName(j['category'] as String),
        employee: j['employee'] as String,
        employeeId: j['employee_id'] as String? ?? '',
        type: j['type'] as String? ?? '',
        status: RequestStatus.values.byName(j['status'] as String),
        fromDate: _parseDate(j['from_date'])!,
        toDate: _parseDate(j['to_date']),
        halfDay: j['half_day'] as bool? ?? false,
        halfDayDate: _parseDate(j['half_day_date']),
        startTime: j['start_time'] as String?,
        endTime: j['end_time'] as String?,
        missedPunch: j['missed_punch'] as String? ?? 'Check In',
        punchTime: j['punch_time'] as String?,
        workedDate: _parseDate(j['worked_date']),
        reason: j['reason'] as String? ?? '',
        approver: j['approver'] as String? ?? '',
        approverId: j['approver_id'] as String? ?? '',
        approvedBy: j['approved_by'] as String?,
        postingDate: _parseDate(j['posting_date']),
        company: j['company'] as String? ?? '',
        department: j['department'] as String? ?? '',
        attachments: [
          for (final a in (j['attachments'] as List? ?? const []))
            Attachment.fromJson(a as Map<String, dynamic>),
        ],
      );

  /// Pending, someone else's, and I am its approver: only then may I approve or reject it.
  bool isAwaitingReviewBy({required String employeeId, required String userId}) =>
      status == RequestStatus.pending && this.employeeId != employeeId && userId.isNotEmpty && approverId == userId;

  HrRequest copyWith({RequestStatus? status, String? approvedBy, List<Attachment>? attachments}) => HrRequest(
        id: id,
        category: category,
        employee: employee,
        employeeId: employeeId,
        fromDate: fromDate,
        type: type,
        status: status ?? this.status,
        toDate: toDate,
        halfDay: halfDay,
        halfDayDate: halfDayDate,
        startTime: startTime,
        endTime: endTime,
        missedPunch: missedPunch,
        punchTime: punchTime,
        workedDate: workedDate,
        reason: reason,
        approver: approver,
        approverId: approverId,
        approvedBy: approvedBy ?? this.approvedBy,
        postingDate: postingDate,
        company: company,
        department: department,
        attachments: attachments ?? this.attachments,
      );
}

/// Inclusive day count, minus 0.5 for a half day. null if dates are invalid.
double? leaveDays(DateTime? from, DateTime? to, bool halfDay) {
  if (from == null || to == null || to.isBefore(from)) return null;
  // Use UTC dates so daylight-saving changes can't make a day 23 hours long.
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays + 1 - (halfDay ? 0.5 : 0);
}
