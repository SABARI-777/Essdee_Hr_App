import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../models/attendance_log.dart';
import '../../providers/attendance_providers.dart';
import 'widgets/attendance_calendar.dart';
import 'widgets/attendance_summary_card.dart';

/// Attendance Logs: month calendar + month summary + tapped-day details.
///
/// ConsumerStatefulWidget = StatefulWidget + `ref`.
/// - Which month / day is selected -> local UI state (setState).
/// - The attendance data -> Riverpod (monthAttendanceProvider).
class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  late DateTime _month; // always the 1st of a month
  int? _selectedDay;

  DateTime get _today => ref.read(todayProvider);
  DateTime get _startMonth => ref.read(attendanceStartMonthProvider);

  @override
  void initState() {
    super.initState();
    _goToThisMonth();
  }

  void _goToThisMonth() {
    _month = DateTime(_today.year, _today.month);
    _selectedDay = _today.day; // open with today selected
  }

  bool _isSameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  bool get _canGoBack => _month.isAfter(_startMonth);
  bool get _canGoForward => !_isSameMonth(_month, _today);

  void _changeMonth(int delta) {
    setState(() {
      // DateTime handles month 0 / 13 -> previous / next year automatically.
      _month = DateTime(_month.year, _month.month + delta);
      _selectedDay = _isSameMonth(_month, _today) ? _today.day : null;
    });
  }

  /// Future days and days before joining can't be tapped.
  bool _isDayEnabled(int day) {
    final date = DateTime(_month.year, _month.month, day);
    return !date.isAfter(_today) && !date.isBefore(_startMonth);
  }

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(monthAttendanceProvider(_month));
    final logs = logsAsync.value; // null while loading / on error

    final lastDayOfMonth = DateTime(_month.year, _month.month + 1, 0);
    // Current month: count only up to today.
    final toDate = lastDayOfMonth.isAfter(_today) ? _today : lastDayOfMonth;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back, color: AppColors.ink),
          // If opened directly (no page behind), fall back to home.
          onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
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
      body: logsAsync.hasError
          ? _ErrorView(
              onRetry: () => ref.invalidate(monthAttendanceProvider(_month)),
            )
          : RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(monthAttendanceProvider(_month));
                await ref.read(monthAttendanceProvider(_month).future);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(12),
                children: [
                  AttendanceCalendar(
                    month: _month,
                    logs: logs,
                    selectedDay: _selectedDay,
                    isDayEnabled: _isDayEnabled,
                    onDaySelected: (day) => setState(() => _selectedDay = day),
                    onPreviousMonth: _canGoBack ? () => _changeMonth(-1) : null,
                    onNextMonth: _canGoForward ? () => _changeMonth(1) : null,
                  ),
                  if (logs != null) ...[
                    const SizedBox(height: 12),
                    AttendanceSummaryCard(
                      fromDate: _month,
                      toDate: toDate,
                      summary: AttendanceSummary.fromLogs(logs.values),
                    ),
                    const SizedBox(height: 12),
                    AttendanceDayDetailsCard(
                      date: _selectedDay == null
                          ? null
                          : DateTime(_month.year, _month.month, _selectedDay!),
                      log: _selectedDay == null ? null : logs[_selectedDay],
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
