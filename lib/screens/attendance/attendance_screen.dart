import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../providers/attendance/attendance_providers.dart';
import 'widgets/attendance_calendar.dart';
import 'widgets/attendance_summary_card.dart';
import '../../models/models.dart';

/// Attendance Logs: month calendar + From/To range summary + tapped-day details.
class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  late DateTime _month; // always the 1st of a month
  int? _selectedDay;
  DateTime? _rangeStart; // normalized to midnight (y, m, d)
  DateTime? _rangeEnd; // normalized to midnight (y, m, d)

  DateTime get _today {
    final t = ref.read(todayProvider);
    return DateTime(t.year, t.month, t.day);
  }

  DateTime get _startDate {
    final s = ref.read(attendanceStartMonthProvider);
    return DateTime(s.year, s.month, s.day);
  }

  DateTime get _startMonth => DateTime(_startDate.year, _startDate.month);

  @override
  void initState() {
    super.initState();
    _goToThisMonth();
  }

  void _goToThisMonth() {
    _month = DateTime(_today.year, _today.month);
    _selectedDay = _today.day;
    // Default report = today only. The user can drag to pick a From–To range.
    _rangeStart = _today;
    _rangeEnd = _today;
  }

  bool _isSameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  bool get _canGoBack => _month.isAfter(_startMonth);
  bool get _canGoForward => !_isSameMonth(_month, _today);

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _selectedDay = _isSameMonth(_month, _today) ? _today.day : null;
    });
  }

  DateTime _normalize(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Future days and days before joining can't be selected.
  bool _isDateEnabled(DateTime date) {
    final d = _normalize(date);
    return !d.isAfter(_today) && !d.isBefore(_startDate);
  }

  DateTime _clampDate(DateTime date) {
    final d = _normalize(date);
    if (d.isBefore(_startDate)) return _startDate;
    if (d.isAfter(_today)) return _today;
    return d;
  }

  void _handleSingleDayTap(int day) {
    final tapped = DateTime(_month.year, _month.month, day);
    if (!_isDateEnabled(tapped)) return;
    setState(() {
      _selectedDay = day;
      // Single tap resets custom range to that single day so details & report match
      _rangeStart = tapped;
      _rangeEnd = tapped;
    });
  }

  void _handleRangeChanged(DateTime start, DateTime end) {
    final s = _clampDate(start);
    final e = _clampDate(end);
    final orderedStart = s.isBefore(e) ? s : e;
    final orderedEnd = s.isAfter(e) ? s : e;

    setState(() {
      _rangeStart = orderedStart;
      _rangeEnd = orderedEnd;
      _selectedDay = _isSameMonth(_month, orderedEnd) ? orderedEnd.day : null;
    });
  }

  List<DateTime> _monthsInRange(DateTime start, DateTime end) {
    final months = <DateTime>[];
    var cursor = DateTime(start.year, start.month);
    final last = DateTime(end.year, end.month);
    while (!cursor.isAfter(last)) {
      months.add(cursor);
      cursor = DateTime(cursor.year, cursor.month + 1);
    }
    return months;
  }

  @override
  Widget build(BuildContext context) {
    final activeStart = _rangeStart ?? DateTime(_month.year, _month.month, 1);
    final activeEnd = _rangeEnd ??
        (() {
          final lastDay = DateTime(_month.year, _month.month + 1, 0);
          return lastDay.isAfter(_today) ? _today : lastDay;
        })();

    final fromDate = activeStart.isBefore(activeEnd) ? activeStart : activeEnd;
    final toDate = activeStart.isAfter(activeEnd) ? activeStart : activeEnd;

        final neededMonths = <DateTime>{
        DateTime(_month.year, _month.month),
        ..._monthsInRange(fromDate, toDate),
      }.toList();
      
      final monthAsyncMap = <DateTime, AsyncValue<Map<int, AttendanceLog>>>{
        for (final m in neededMonths) m: ref.watch(monthAttendanceProvider(m)),
      };

    final currentMonthLogs = monthAsyncMap[DateTime(_month.year, _month.month)]?.value;
    final hasAnyError = monthAsyncMap.values.any((a) => a.hasError);

    final allRangeMonthsLoaded = _monthsInRange(fromDate, toDate)
        .every((m) => monthAsyncMap[m]?.value != null);

    final rangeLogs = <AttendanceLog>[];
    if (allRangeMonthsLoaded) {
      for (final m in _monthsInRange(fromDate, toDate)) {
        final map = monthAsyncMap[m]!.value!;
        for (final entry in map.entries) {
          final logDate = DateTime(m.year, m.month, entry.key);
          if (!logDate.isBefore(fromDate) && !logDate.isAfter(toDate)) {
            rangeLogs.add(entry.value);
          }
        }
      }
    }

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back, color: AppColors.ink),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: const Text(
          'Attendance Logs',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: 'This month',
              onPressed: () => setState(_goToThisMonth),
              icon: const Icon(Icons.today_outlined, color: AppColors.muted),
            ),
          ),
        ],
      ),
      body: hasAnyError
          ? _ErrorView(
              onRetry: () {
                for (final m in neededMonths) {
                  ref.invalidate(monthAttendanceProvider(m));
                }
              },
            )
          : RefreshIndicator(
              onRefresh: () async {
                for (final m in neededMonths) {
                  ref.invalidate(monthAttendanceProvider(m));
                }
                await Future.wait([
                  for (final m in neededMonths)
                    ref.read(monthAttendanceProvider(m).future),
                ]);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(12),
                children: [
                  AttendanceCalendar(
                    month: _month,
                    logs: currentMonthLogs,
                    selectedDay: _selectedDay,
                    rangeStart: fromDate,
                    rangeEnd: toDate,
                    isDateEnabled: _isDateEnabled,
                    clampDate: _clampDate,
                    onDaySelected: _handleSingleDayTap,
                    onRangeChanged: _handleRangeChanged,
                    onPreviousMonth: _canGoBack ? () => _changeMonth(-1) : null,
                    onNextMonth: _canGoForward ? () => _changeMonth(1) : null,
                  ),
                  if (allRangeMonthsLoaded) ...[
                    const SizedBox(height: 12),
                    AttendanceSummaryCard(
                      fromDate: fromDate,
                      toDate: toDate,
                      summary: AttendanceSummary.fromLogs(rangeLogs),
                    ),
                    const SizedBox(height: 12),
                    AttendanceDayDetailsCard(
                      date: _selectedDay == null
                          ? null
                          : DateTime(_month.year, _month.month, _selectedDay!),
                      log: _selectedDay == null
                          ? null
                          : currentMonthLogs?[_selectedDay],
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorView({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            "Couldn't load attendance",
            style: TextStyle(color: AppColors.ink, fontSize: 14),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}