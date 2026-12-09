import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../providers/attendance/attendance_providers.dart';
import 'widgets/attendance_calendar.dart';
import 'widgets/attendance_summary_card.dart';
import '../../models/models.dart';

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  late DateTime _month; // always the 1st of a month
  int? _selectedDay;
  DateTime? _rangeStart; // normalized to midnight (y, m, d)
  DateTime? _rangeEnd;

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
    _rangeStart = _today;
    _rangeEnd = _today;
  }

  bool _isSameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  bool get _canGoBack => _month.isAfter(_startMonth);
  bool get _canGoForward => !_isSameMonth(_month, _today);

  /// The summary follows the month on screen: today in this month, else the whole month
  /// (ranges are dragged inside one month, so an old range would describe a hidden month).
  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      if (_isSameMonth(_month, _today)) return _goToThisMonth();
      _selectedDay = null;
      _rangeStart = null;
      _rangeEnd = null;
    });
  }

  DateTime _normalize(DateTime d) => DateTime(d.year, d.month, d.day);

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
      // A tap resets the range to that day so details and report match.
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
    // The getters read these; watching here rebuilds when the joining date arrives.
    ref.watch(todayProvider);
    ref.watch(attendanceStartMonthProvider);
    final activeStart = _rangeStart ?? DateTime(_month.year, _month.month, 1);
    final activeEnd = _rangeEnd ??
        (() {
          final lastDay = DateTime(_month.year, _month.month + 1, 0);
          return lastDay.isAfter(_today) ? _today : lastDay;
        })();

    final fromDate = activeStart.isBefore(activeEnd) ? activeStart : activeEnd;
    final toDate = activeStart.isAfter(activeEnd) ? activeStart : activeEnd;

    final rangeMonths = _monthsInRange(fromDate, toDate);
    final neededMonths = <DateTime>{DateTime(_month.year, _month.month), ...rangeMonths}.toList();
    final monthAsyncMap = <DateTime, AsyncValue<Map<int, AttendanceLog>>>{
      for (final m in neededMonths) m: ref.watch(monthAttendanceProvider(m)),
    };

    final currentAsync = monthAsyncMap[DateTime(_month.year, _month.month)]!;
    final rangeError = monthAsyncMap.values.map((a) => a.error).nonNulls.firstOrNull;
    final allRangeMonthsLoaded = rangeMonths.every((m) => monthAsyncMap[m]?.value != null);

    final rangeLogs = <AttendanceLog>[];
    if (allRangeMonthsLoaded) {
      for (final m in rangeMonths) {
        final map = monthAsyncMap[m]!.value!;
        for (final entry in map.entries) {
          final logDate = DateTime(m.year, m.month, entry.key);
          if (!logDate.isBefore(fromDate) && !logDate.isAfter(toDate)) {
            rangeLogs.add(entry.value);
          }
        }
      }
    }

    void reload() {
      for (final m in neededMonths) {
        ref.invalidate(monthAttendanceProvider(m));
      }
    }

    Widget page(Map<int, AttendanceLog>? currentMonthLogs) => ListView(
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
                date: _selectedDay == null ? null : DateTime(_month.year, _month.month, _selectedDay!),
                log: _selectedDay == null ? null : currentMonthLogs?[_selectedDay],
              ),
            ],
          ],
        );

    return SubPageScaffold(
      title: 'Attendance Logs',
      actions: [
        IconButton(
          tooltip: 'This month',
          onPressed: () => setState(_goToThisMonth),
          icon: const Icon(Icons.today_outlined, color: AppColors.muted),
        ),
      ],
      body: AsyncBody(
        value: currentAsync,
        loading: page(null), // the calendar shows while its month loads
        errorText: "Couldn't load attendance",
        refreshError: rangeError, // another month of the range failed: keep this one, show the bar
        onRetry: reload,
        onRefresh: () async {
          reload();
          await Future.wait([for (final m in neededMonths) ref.read(monthAttendanceProvider(m).future)]);
        },
        builder: page,
      ),
    );
  }
}
