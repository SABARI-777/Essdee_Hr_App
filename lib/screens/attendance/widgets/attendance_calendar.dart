import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import '../../../widgets/widgets.dart';
import 'calendar_day_grid.dart';
import 'calendar_header.dart';

/// Month header (title + prev/next), Mon–Sun grid, and the legend.
/// Touch a day = that one day. Touch the From day and drag to the To day
/// = a From–To range (no long-press needed).
class AttendanceCalendar extends StatefulWidget {
  final DateTime month; // first day of the shown month
  final Map<int, AttendanceLog>? logs; // null while loading
  final int? selectedDay;
  final DateTime? rangeStart;
  final DateTime? rangeEnd;
  final bool Function(DateTime date) isDateEnabled;
  final DateTime Function(DateTime date) clampDate;
  final ValueChanged<int> onDaySelected;
  final void Function(DateTime start, DateTime end) onRangeChanged;
  final VoidCallback? onPreviousMonth; // null -> button disabled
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
  DateTime? _dragAnchor; // the From day where the finger went down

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

  // ---- Touch & drag selection ----
  // A Listener gets the raw finger events (down / move / up), so we can
  // follow the finger ourselves. Only one finger is followed at a time.
  int? _pointer; // id of the finger we are following
  int? _lastDragDay; // avoid a rebuild on every pixel of movement

  void _onPointerDown(PointerDownEvent event) {
    if (_pointer != null) return; // ignore a second finger
    final day = _hitTestDay(event.position);
    if (day == null) return; // touched a gap / empty cell
    final date = _dateForDay(day);
    if (!widget.isDateEnabled(date)) return; // future / before joining
    _pointer = event.pointer;
    _dragAnchor = date;
    _lastDragDay = day;
    widget.onDaySelected(day); // From = To = this day (same as a tap)
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer || _dragAnchor == null) return;
    final hitDay = _hitTestDay(event.position);
    if (hitDay == null || hitDay == _lastDragDay) return; // nothing new
    _lastDragDay = hitDay;

    final target = widget.clampDate(_dateForDay(hitDay));
    if (!widget.isDateEnabled(target)) return;

    final anchor = _dragAnchor!;
    final start = anchor.isBefore(target) ? anchor : target;
    final end = anchor.isAfter(target) ? anchor : target;
    widget.onRangeChanged(start, end);
  }

  void _onPointerEnd(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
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
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 60),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            CalendarDragArea(
              onPointerDown: _onPointerDown,
              onPointerMove: _onPointerMove,
              onPointerEnd: _onPointerEnd,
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
