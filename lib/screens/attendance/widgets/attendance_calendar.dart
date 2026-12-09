import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import '../../../widgets/widgets.dart';
import 'calendar_day_grid.dart';
import 'calendar_header.dart';

/// Tap a day, or touch the From day and drag to the To day for a range.
class AttendanceCalendar extends StatefulWidget {
  final DateTime month;
  final Map<int, AttendanceLog>? logs;
  final int? selectedDay;
  final DateTime? rangeStart;
  final DateTime? rangeEnd;
  final bool Function(DateTime date) isDateEnabled;
  final DateTime Function(DateTime date) clampDate;
  final ValueChanged<int> onDaySelected;
  final void Function(DateTime start, DateTime end) onRangeChanged;
  final VoidCallback? onPreviousMonth;
  final VoidCallback? onNextMonth;

  const AttendanceCalendar({
    super.key,
    required this.month,
    required this.logs,
    required this.selectedDay,
    required this.rangeStart,
    required this.rangeEnd,
    required this.isDateEnabled,
    required this.clampDate,
    required this.onDaySelected,
    required this.onRangeChanged,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  @override
  State<AttendanceCalendar> createState() => _AttendanceCalendarState();
}

class _AttendanceCalendarState extends State<AttendanceCalendar> {
  final Map<int, GlobalKey> _dayKeys = {};
  DateTime? _dragAnchor;

  GlobalKey _keyForDay(int day) => _dayKeys.putIfAbsent(day, () => GlobalKey());

  DateTime _dateForDay(int day) =>
      DateTime(widget.month.year, widget.month.month, day);

  int? _hitTestDay(Offset globalPosition) {
    for (final entry in _dayKeys.entries) {
      final ctx = entry.value.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) continue;
      final topLeft = box.localToGlobal(Offset.zero);
      final rect = topLeft & box.size;
      if (rect.contains(globalPosition)) {
        return entry.key;
      }
    }
    return null;
  }

  int? _lastDragDay; // avoid a rebuild on every pixel of movement

  void _onDragStart(Offset position) {
    final day = _hitTestDay(position);
    if (day == null) return;
    final date = _dateForDay(day);
    if (!widget.isDateEnabled(date)) return; // future / before joining
    _dragAnchor = date;
    _lastDragDay = day;
    widget.onDaySelected(day);
  }

  void _onDragUpdate(Offset position) {
    if (_dragAnchor == null) return;
    final hitDay = _hitTestDay(position);
    if (hitDay == null || hitDay == _lastDragDay) return;
    _lastDragDay = hitDay;

    final target = widget.clampDate(_dateForDay(hitDay));
    if (!widget.isDateEnabled(target)) return;

    final anchor = _dragAnchor!;
    final start = anchor.isBefore(target) ? anchor : target;
    final end = anchor.isAfter(target) ? anchor : target;
    widget.onRangeChanged(start, end);
  }

  void _onDragEnd() {
    _dragAnchor = null;
    _lastDragDay = null;
  }

  DateTime? get _normalizedStart {
    final a = widget.rangeStart;
    final b = widget.rangeEnd;
    if (a == null || b == null) return null;
    return a.isBefore(b) ? a : b;
  }

  DateTime? get _normalizedEnd {
    final a = widget.rangeStart;
    final b = widget.rangeEnd;
    if (a == null || b == null) return null;
    return a.isAfter(b) ? a : b;
  }

  @override
  Widget build(BuildContext context) {
    final logs = widget.logs;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          CalendarMonthHeader(
            month: widget.month,
            onPreviousMonth: widget.onPreviousMonth,
            onNextMonth: widget.onNextMonth,
          ),
          const SizedBox(height: 12),
          const CalendarWeekdayRow(),
          const SizedBox(height: 10),
          if (logs == null)
            const CalendarSkeleton()
          else
            CalendarDragArea(
              onDragStart: _onDragStart,
              onDragUpdate: _onDragUpdate,
              onDragEnd: _onDragEnd,
              child: CalendarDayGrid(
                month: widget.month,
                logs: logs,
                selectedDay: widget.selectedDay,
                rangeStart: _normalizedStart,
                rangeEnd: _normalizedEnd,
                isDateEnabled: widget.isDateEnabled,
                keyForDay: _keyForDay,
              ),
            ),
          const SizedBox(height: 16),
          const CalendarLegend(),
        ],
      ),
    );
  }
}
