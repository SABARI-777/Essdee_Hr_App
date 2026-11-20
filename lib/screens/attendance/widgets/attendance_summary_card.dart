import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/attendance_log.dart';
import '../../../widgets/app_card.dart';
import 'attendance_status_style.dart';

/// From/To dates + the 5 count tiles for the shown month.
class AttendanceSummaryCard extends StatelessWidget {
  final DateTime fromDate;
  final DateTime toDate;
  final AttendanceSummary summary;

  const AttendanceSummaryCard({
    super.key,
    required this.fromDate,
    required this.toDate,
    required this.summary,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _DateField(label: 'From Date', date: fromDate)),
              Expanded(child: _DateField(label: 'To Date', date: toDate)),
            ],
          ),
          const SizedBox(height: 14),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            // Fixed height (not aspectRatio) so tiles don't get too short
            // on narrow phones and overflow.
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 58,
            ),
            children: [
              _StatTile(count: summary.totalDays, label: 'Total days'),
              _StatTile(count: summary.present, label: 'Present'),
              _StatTile(count: summary.halfDay, label: 'Half Day'),
              _StatTile(count: summary.absent, label: 'Absent'),
              _StatTile(count: summary.holiday, label: 'Holiday'),
            ],
          ),
        ],
      ),
    );
  }
}

/// Details of the tapped day: status badge, In/Out time, note.
class AttendanceDayDetailsCard extends StatelessWidget {
  final DateTime? date; // null -> no day selected
  final AttendanceLog? log; // null -> nothing recorded on that day

  const AttendanceDayDetailsCard({super.key, required this.date, required this.log});

  @override
  Widget build(BuildContext context) {
    final date = this.date;
    if (date == null) {
      return const AppCard(
        padding: EdgeInsets.all(14),
        child: SizedBox(
          width: double.infinity,
          child: Text(
            'Tap a day to see its details.',
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ),
      );
    }

    final status = log?.status ?? AttendanceStatus.none;
    final hasPunch = log?.checkIn != null || log?.checkOut != null;

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Details (${formatNumericDate(date)})',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: status.backgroundColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  status.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: status.textColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (hasPunch)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Text('In: ${formatTime(log?.checkIn)}', style: _punchStyle),
                  const SizedBox(width: 16),
                  Text('Out: ${formatTime(log?.checkOut)}', style: _punchStyle),
                ],
              ),
            ),
          Text(
            log?.note ?? 'No attendance log available for this day.',
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ),
    );
  }

  static const _punchStyle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: Color(0xFF374151),
  );
}

class _DateField extends StatelessWidget {
  final String label;
  final DateTime date;

  const _DateField({required this.label, required this.date});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        const SizedBox(height: 4),
        Text(
          formatNumericDate(date),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final int count;
  final String label;

  const _StatTile({required this.count, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FB),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$count',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
