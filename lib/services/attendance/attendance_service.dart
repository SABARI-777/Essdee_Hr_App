import '../../models/attendance_log.dart';
import '../core/sample_data.dart';

abstract interface class AttendanceService {
  /// Only days that have a record.
  Future<List<AttendanceLog>> fetchAttendance({required int year, required int month});

  void clearSession();
}

class SampleAttendanceService implements AttendanceService {
  const SampleAttendanceService();

  @override
  void clearSession() {}

  @override
  Future<List<AttendanceLog>> fetchAttendance({required int year, required int month}) async {
    await Future.delayed(SampleData.fakeDelay);
    return SampleData.attendance.where((log) => log.date.year == year && log.date.month == month).toList();
  }
}
