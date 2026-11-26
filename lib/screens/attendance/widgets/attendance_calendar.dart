import 'package:flutter/gestures.dart' show EagerGestureRecognizer;
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/attendance_log.dart';
import '../../../widgets/app_card.dart';
import 'attendance_status_style.dart';

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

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

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(
      widget.month.year,
      widget.month.month + 1,
      0,
    ).day;
    final leadingEmptyCells =
        DateTime(widget.month.year, widget.month.month, 1).weekday - 1;

    final rangeStart = _normalizedStart;
    final rangeEnd = _normalizedEnd;

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_monthNames[widget.month.month - 1]} ${widget.month.year}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accent,
                  ),
                ),
              ),
              _NavSquareButton(
                icon: Icons.chevron_left,
                tooltip: 'Previous month',
                onTap: widget.onPreviousMonth,
              ),
              const SizedBox(width: 8),
              _NavSquareButton(
                icon: Icons.chevron_right,
                tooltip: 'Next month',
                onTap: widget.onNextMonth,
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Tap a day for details · Touch the From date and drag to the To date for a report',
              style: TextStyle(fontSize: 11, color: AppColors.muted),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final d in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'])
                _WeekdayLabel(d),
            ],
          ),
          const SizedBox(height: 10),
          if (widget.logs == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 60),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            // EagerGestureRecognizer claims the touch right away, so the page
            // does not scroll while the finger drags across the days.
            RawGestureDetector(
              gestures: {
                EagerGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      EagerGestureRecognizer
                    >(EagerGestureRecognizer.new, (_) {}),
              },
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _onPointerDown,
                onPointerMove: _onPointerMove,
                onPointerUp: _onPointerEnd,
                onPointerCancel: _onPointerEnd,
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: leadingEmptyCells + daysInMonth,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.78,
                  ),
                  itemBuilder: (context, index) {
                    if (index < leadingEmptyCells) {
                      return const SizedBox.shrink();
                    }
                    final day = index - leadingEmptyCells + 1;
                    final cellDate = _dateForDay(day);
                    final enabled = widget.isDateEnabled(cellDate);

                    final isRangeEndpoint =
                        (rangeStart != null &&
                            _isSameDay(cellDate, rangeStart)) ||
                        (rangeEnd != null && _isSameDay(cellDate, rangeEnd));
                    final isInRange =
                        rangeStart != null &&
                        rangeEnd != null &&
                        !cellDate.isBefore(rangeStart) &&
                        !cellDate.isAfter(rangeEnd);

                    final isSelected =
                        isRangeEndpoint ||
                        (rangeStart == null && day == widget.selectedDay);

                    return _DayCell(
                      key: _keyForDay(day),
                      day: day,
                      status:
                          widget.logs![day]?.status ?? AttendanceStatus.none,
                      isSelected: isSelected,
                      isInRange: isInRange,
                      enabled: enabled,
                    );
                  },
                ),
              ),
            ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                for (final s in AttendanceStatus.values)
                  if (s != AttendanceStatus.none) _LegendItem(status: s),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final int day;
  final AttendanceStatus status;
  final bool isSelected;
  final bool isInRange;
  final bool enabled;

  const _DayCell({
    super.key,
    required this.day,
    required this.status,
    required this.isSelected,
    required this.isInRange,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    const selectedColor = AppColors.accent;
    const rangeTint = AppColors.soft;
    final hasRecord = status != AttendanceStatus.none;

    // Touches are handled by the calendar's Listener (tap + drag).
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Container(
        decoration: BoxDecoration(
          color: isInRange && !isSelected ? rangeTint : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? selectedColor
                : isInRange
                ? AppColors.midLine
                : AppColors.line,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? selectedColor : Colors.transparent,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6.5),
                  ),
                ),
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: isSelected
                        ? Colors.white
                        : hasRecord
                        ? AppColors.ink
                        : const Color(0xFF9CA3AF),
                  ),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 2),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: status.backgroundColor,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(6.5),
                ),
              ),
              child: Text(
                status.shortLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: status.textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavSquareButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _NavSquareButton({
    required this.icon,
    required this.tooltip,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: enabled ? AppColors.soft : AppColors.field,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 20,
            color: enabled ? AppColors.accent : AppColors.midLine,
          ),
        ),
      ),
    );
  }
}

class _WeekdayLabel extends StatelessWidget {
  final String text;
  const _WeekdayLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.muted,
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final AttendanceStatus status;

  const _LegendItem({required this.status});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: status.backgroundColor,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: status.textColor, width: 1.5),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          status.label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.ink,
          ),
        ),
      ],
    );
  }
}
