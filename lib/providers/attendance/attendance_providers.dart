import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/attendance_log.dart';
import '../core/service_providers.dart';
import '../employee/employee_providers.dart';

/// Today's date (time removed). Behind a provider so tests can fix "today".
final todayProvider = Provider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

/// Earliest month the employee can browse: the Employee's date_of_joining.
/// Not loaded yet / not set -> one year back from today.
final attendanceStartMonthProvider = Provider<DateTime>((ref) {
  final joined = ref.watch(currentEmployeeProvider).value?.dateOfJoining;
  final today = ref.watch(todayProvider);
  return joined ?? DateTime(today.year - 1, today.month);
});

/// Attendance logs of one month, keyed by day number (1..31) for quick lookup.
///
/// `.family` = one provider per argument. The argument is the first day of
/// the month, e.g. DateTime(2026, 11). Each month is fetched once and cached
/// while the screen is open; `autoDispose` frees it when the screen closes.
final monthAttendanceProvider = FutureProvider.autoDispose
    .family<Map<int, AttendanceLog>, DateTime>((ref, month) async {
  final logs = await ref
      .watch(attendanceServiceProvider)
      .fetchAttendance(year: month.year, month: month.month);
  return {for (final log in logs) log.date.day: log};
});
