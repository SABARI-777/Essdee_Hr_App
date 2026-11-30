import '../../models/attendance_log.dart';
import '../core/frappe_session.dart';
import '../core/frappe_values.dart';
import 'attendance_service.dart';

class FrappeAttendanceService implements AttendanceService {
  final FrappeSession session;

  FrappeAttendanceService(this.session);

  List<Map<String, dynamic>>? _holidays;

  @override
  void clearSession() {
    session.clear();
    _holidays = null;
  }

  /// Submitted Attendance docs of the month + holidays from the Holiday List.
  @override
  Future<List<AttendanceLog>> fetchAttendance({required int year, required int month}) async {
    final me = await session.me();
    final first = DateTime(year, month);
    final last = DateTime(year, month + 1, 0);
    final rows = await session.api.getList('Attendance',
        fields: ['attendance_date', 'status', 'in_time', 'out_time', 'leave_type'],
        filters: [
          ['employee', '=', me.employeeId],
          ['docstatus', '=', 1],
          ['attendance_date', 'between', [frappeDate(first), frappeDate(last)]],
        ],
        limit: 31);
    final logs = {for (final log in rows.map(_attendanceLog).nonNulls) log.date.day: log};

    _holidays ??= (await session.api.get('hrms.api.get_holidays_for_employee', {'employee': me.employeeId})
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
