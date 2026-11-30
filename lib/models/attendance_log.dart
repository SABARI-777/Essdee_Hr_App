/// Attendance status for one day: Frappe "Attendance".status plus Holiday.
enum AttendanceStatus {
  present('Present', 'P'),
  absent('Absent', 'A'),
  halfDay('Half Day', 'HD'),
  holiday('Holiday', 'H'),
  none('No Record', '-'); // nothing recorded (e.g. future day, not synced)

  const AttendanceStatus(this.label, this.shortLabel);
  final String label;
  final String shortLabel;
}

class AttendanceLog {
  final DateTime date;
  final AttendanceStatus status;
  final String? checkIn; // "HH:mm" (Frappe Time format), null if no punch
  final String? checkOut;
  final String? note;

  const AttendanceLog({
    required this.date,
    required this.status,
    this.checkIn,
    this.checkOut,
    this.note,
  });
}

class AttendanceSummary {
  final int present;
  final int absent;
  final int halfDay;
  final int holiday;

  const AttendanceSummary({
    this.present = 0,
    this.absent = 0,
    this.halfDay = 0,
    this.holiday = 0,
  });

  /// Days that have a record (No Record days are not counted).
  int get totalDays => present + absent + halfDay + holiday;

  factory AttendanceSummary.fromLogs(Iterable<AttendanceLog> logs) {
    int count(AttendanceStatus s) => logs.where((l) => l.status == s).length;
    return AttendanceSummary(
      present: count(AttendanceStatus.present),
      absent: count(AttendanceStatus.absent),
      halfDay: count(AttendanceStatus.halfDay),
      holiday: count(AttendanceStatus.holiday),
    );
  }
}
