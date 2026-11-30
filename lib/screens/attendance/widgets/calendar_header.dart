import 'package:material_ui/material_ui.dart';

import '../../../constants/app_colors.dart';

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

/// Month title with previous/next buttons and the usage hint below.
class CalendarMonthHeader extends StatelessWidget {
  final DateTime month;
  final VoidCallback? onPreviousMonth; // null -> button disabled
  final VoidCallback? onNextMonth;

  const CalendarMonthHeader({
    super.key,
    required this.month,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${_monthNames[month.month - 1]} ${month.year}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent,
                ),
              ),
            ),
            MonthNavigationButton(
              icon: Icons.chevron_left,
              tooltip: 'Previous month',
              onTap: onPreviousMonth,
            ),
            const SizedBox(width: 8),
            MonthNavigationButton(
              icon: Icons.chevron_right,
              tooltip: 'Next month',
              onTap: onNextMonth,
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
      ],
    );
  }
}

/// Square chevron button; greyed out when [onTap] is null.
class MonthNavigationButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const MonthNavigationButton({
    super.key,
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

/// Mon–Sun column labels above the day grid.
class CalendarWeekdayRow extends StatelessWidget {
  const CalendarWeekdayRow({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final weekday in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'])
          Expanded(
            child: Center(
              child: Text(
                weekday,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.muted,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
