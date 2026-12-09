import 'package:material_ui/material_ui.dart';

import '../../../widgets/widgets.dart';

/// Null callbacks disable fields.
class CompOffDetailsCard extends StatelessWidget {
  final DateTime? workedDate;
  final DateTime? leaveDate;
  final String? startTime;
  final String? endTime;
  final Widget reasonField;
  final ValueChanged<DateTime>? onWorkedDateChanged;
  final ValueChanged<DateTime>? onLeaveDateChanged;
  final ValueChanged<String>? onStartTimeChanged;
  final ValueChanged<String>? onEndTimeChanged;

  const CompOffDetailsCard({
    super.key,
    required this.workedDate,
    required this.leaveDate,
    required this.startTime,
    required this.endTime,
    required this.reasonField,
    required this.onWorkedDateChanged,
    required this.onLeaveDateChanged,
    required this.onStartTimeChanged,
    required this.onEndTimeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return FormSectionCard(
      title: 'Comp Off details',
      children: [
        TwoColumns(
          left: DateField(
            label: 'Worked Date',
            lastDate: DateUtils.dateOnly(DateTime.now()), // today or earlier
            value: workedDate,
            onChanged: onWorkedDateChanged,
          ),
          right: DateField(
            label: 'Leave Date',
            lastDate: DateUtils.dateOnly(DateTime.now()), // today or earlier
            value: leaveDate,
            onChanged: onLeaveDateChanged,
          ),
        ),
        TwoColumns(
          left: TimeField(
            label: 'Start Time',
            value: startTime,
            onChanged: onStartTimeChanged,
          ),
          right: TimeField(
            label: 'End Time',
            value: endTime,
            onChanged: onEndTimeChanged,
          ),
        ),
        reasonField,
      ],
    );
  }
}
