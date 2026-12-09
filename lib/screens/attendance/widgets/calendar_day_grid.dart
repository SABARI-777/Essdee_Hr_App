import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

import '../../../constants/app_colors.dart';
import '../../../models/models.dart';
import '../../../widgets/feedback/skeleton.dart';
import 'attendance_status_style.dart';

/// Tap a day; drag sideways, or long-press and drag, across days for a range.
/// A vertical swipe still scrolls and pulls to refresh the page.
class CalendarDragArea extends StatelessWidget {
  final ValueChanged<Offset> onDragStart; // global position
  final ValueChanged<Offset> onDragUpdate;
  final VoidCallback onDragEnd;
  final Widget child;

  const CalendarDragArea({
    super.key,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down, // the range starts where the finger went down
      onTapUp: (details) {
        onDragStart(details.globalPosition);
        onDragEnd();
      },
      onPanStart: (details) => onDragStart(details.globalPosition),
      onPanUpdate: (details) => onDragUpdate(details.globalPosition),
      onPanEnd: (_) => onDragEnd(),
      onPanCancel: onDragEnd,
      onLongPressStart: (details) => onDragStart(details.globalPosition),
      onLongPressMoveUpdate: (details) => onDragUpdate(details.globalPosition),
      onLongPressEnd: (_) => onDragEnd(),
      child: child,
    );
  }
}

class CalendarDayGrid extends StatelessWidget {
  final DateTime month;
  final Map<int, AttendanceLog> logs;
  final int? selectedDay;
  final DateTime? rangeStart; // already ordered: start <= end
  final DateTime? rangeEnd;
  final bool Function(DateTime date) isDateEnabled;
  final GlobalKey Function(int day) keyForDay;

  const CalendarDayGrid({
    super.key,
    required this.month,
    required this.logs,
    required this.selectedDay,
    required this.rangeStart,
    required this.rangeEnd,
    required this.isDateEnabled,
    required this.keyForDay,
  });

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leadingEmptyCells = DateTime(month.year, month.month, 1).weekday - 1;

    return LayoutBuilder(
      builder: (context, constraints) => GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: leadingEmptyCells + daysInMonth,
        gridDelegate: calendarGridDelegate(context, constraints.maxWidth),
        itemBuilder: (context, index) {
          if (index < leadingEmptyCells) return const SizedBox.shrink();
          return _buildCell(index - leadingEmptyCells + 1);
        },
      ),
    );
  }

  Widget _buildCell(int day) {
    final cellDate = DateTime(month.year, month.month, day);
    final start = rangeStart;
    final end = rangeEnd;
    final isRangeEndpoint = (start != null && _isSameDay(cellDate, start)) ||
        (end != null && _isSameDay(cellDate, end));
    final isInRange = start != null &&
        end != null &&
        !cellDate.isBefore(start) &&
        !cellDate.isAfter(end);

    return CalendarDayCell(
      key: keyForDay(day),
      day: day,
      status: logs[day]?.status ?? AttendanceStatus.none,
      isSelected: isRangeEndpoint || (start == null && day == selectedDay),
      isInRange: isInRange,
      enabled: isDateEnabled(cellDate),
    );
  }
}

class CalendarDayCell extends StatelessWidget {
  final int day;
  final AttendanceStatus status;
  final bool isSelected;
  final bool isInRange;
  final bool enabled;

  const CalendarDayCell({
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
                            : AppColors.disabled,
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

class CalendarLegend extends StatelessWidget {
  const CalendarLegend({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Wrap(
        spacing: 14,
        runSpacing: 8,
        children: [
          for (final status in AttendanceStatus.values)
            if (status != AttendanceStatus.none) CalendarLegendItem(status: status),
        ],
      ),
    );
  }
}

class CalendarLegendItem extends StatelessWidget {
  final AttendanceStatus status;

  const CalendarLegendItem({super.key, required this.status});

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

/// Seven day columns [width] wide in total. A cell is 0.78 as wide as tall, but grows taller
/// when large text needs it (the day number and the status label are stacked in it).
SliverGridDelegate calendarGridDelegate(BuildContext context, double width) {
  const spacing = 8.0;
  final text = MediaQuery.textScalerOf(context);
  final cellWidth = (width - 6 * spacing) / 7;
  // Line heights of the 16 px day and the 11 px label, plus the label's padding.
  final textHeight = text.scale(16) * 1.3 + text.scale(11) * 1.3 + 4;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: 7,
    mainAxisSpacing: spacing,
    crossAxisSpacing: spacing,
    mainAxisExtent: math.max(cellWidth / 0.78, textHeight),
  );
}

/// Placeholder day cells while the month's logs load.
class CalendarSkeleton extends StatelessWidget {
  const CalendarSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Skeleton(
        child: LayoutBuilder(
          builder: (context, constraints) => GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: calendarGridDelegate(context, constraints.maxWidth),
            children: List.generate(35, (_) => const SkeletonBox(radius: 10)),
          ),
        ),
      );
}
