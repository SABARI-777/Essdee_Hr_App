import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/attendance_log.dart';
import '../core/cache.dart';
import '../core/service_providers.dart';
import '../employee/employee_providers.dart';

/// Behind a provider so tests can fix "today".
final todayProvider = Provider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

/// Employee's date_of_joining, or one year back when unknown.
final attendanceStartMonthProvider = Provider<DateTime>((ref) {
  final joined = ref.watch(currentEmployeeProvider).value?.dateOfJoining;
  final today = ref.watch(todayProvider);
  return joined ?? DateTime(today.year - 1, today.month);
});

/// One month's logs keyed by day number; the argument is the month's first day.
final monthAttendanceProvider = FutureProvider.autoDispose
    .family<Map<int, AttendanceLog>, DateTime>((ref, month) async {
  ref.cacheFor(listCacheDuration);
  final logs = await ref
      .watch(attendanceServiceProvider)
      .fetchAttendance(year: month.year, month: month.month);
  return {for (final log in logs) log.date.day: log};
});
