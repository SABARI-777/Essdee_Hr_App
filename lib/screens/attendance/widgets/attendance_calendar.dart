import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/attendance_log.dart';
import '../../../widgets/app_card.dart';
import 'attendance_status_style.dart';

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// Month header (title + prev/next), Mon–Sun grid and the legend.
///
/// This widget only draws. The screen decides which month is shown,
/// which day is selected and which days can be tapped.
class AttendanceCalendar extends StatelessWidget {
  final DateTime month; // first day of the shown month
  final Map<int, AttendanceLog>? logs; // null while loading
  final int? selectedDay;
  final bool Function(int day) isDayEnabled;
  final ValueChanged<int> onDaySelected;
  final VoidCallback? onPreviousMonth; // null -> button disabled
  final VoidCallback? onNextMonth;

  const AttendanceCalendar({
    super.key,
    required this.month,
    required this.logs,
    required this.selectedDay,
    required this.isDayEnabled,
    required this.onDaySelected,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // weekday: Mon=1 ... Sun=7 -> number of empty cells before day 1
    final leadingEmptyCells = DateTime(month.year, month.month, 1).weekday - 1;

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_monthNames[month.month - 1]} ${month.year}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
              _NavSquareButton(
                icon: Icons.chevron_left,
                tooltip: 'Previous month',
                onTap: onPreviousMonth,
              ),
              const SizedBox(width: 8),
              _NavSquareButton(
                icon: Icons.chevron_right,
                tooltip: 'Next month',
                onTap: onNextMonth,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final d in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'])
                _WeekdayLabel(d),
            ],
          ),
          const SizedBox(height: 10),
          if (logs == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 60),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            GridView.builder(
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
                if (index < leadingEmptyCells) return const SizedBox.shrink();
                final day = index - leadingEmptyCells + 1;
                return _DayCell(
                  day: day,
                  status: logs![day]?.status ?? AttendanceStatus.none,
                  isSelected: day == selectedDay,
                  enabled: isDayEnabled(day),
                  onTap: () => onDaySelected(day),
                );
              },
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
  final bool enabled;
  final VoidCallback onTap;

  const _DayCell({
    required this.day,
    required this.status,
    required this.isSelected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const selectedColor = Color(0xFF2B4C7E);
    final hasRecord = status != AttendanceStatus.none;

    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.45, // future / before-joining days look faded
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? selectedColor : const Color(0xFFE5E7EB),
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
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(6.5)),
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
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(6.5)),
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
      ),
    );
  }
}

class _NavSquareButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _NavSquareButton({required this.icon, required this.tooltip, this.onTap});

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
            color: enabled ? const Color(0xFFF3F4F6) : const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 20,
            color: enabled ? const Color(0xFF374151) : const Color(0xFFD1D5DB),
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
