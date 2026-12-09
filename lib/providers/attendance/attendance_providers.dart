import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/attendance_log.dart';
import '../core/cache.dart';
import '../core/service_providers.dart';
import '../employee/employee_providers.dart';

/// Behind a provider so tests can fix "today". Moves to the next day at midnight.
final todayProvider = Provider<DateTime>((ref) {
  final now = DateTime.now();
  final midnight = DateTime(now.year, now.month, now.day + 1);
  final timer = Timer(midnight.difference(now), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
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
    .family<Map<int, AttendanceLog>, DateTime>((ref, month) {
  final service = ref.watch(attendanceServiceProvider);
  return ref.cacheFor(listCacheDuration, () async {
    final logs = await service.fetchAttendance(year: month.year, month: month.month);
    return {for (final log in logs) log.date.day: log};
  });
});
