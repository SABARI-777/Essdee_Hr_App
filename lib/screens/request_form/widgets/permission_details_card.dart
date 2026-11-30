import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import '../../../widgets/widgets.dart';

/// Permission type with start and end date and time. Null callbacks disable fields.
class PermissionDetailsCard extends StatelessWidget {
  final String? type;
  final DateTime? fromDate;
  final DateTime? toDate;
  final String? startTime;
  final String? endTime;
  final Widget reasonField;
  final ValueChanged<String>? onTypeChanged;
  final ValueChanged<DateTime>? onFromDateChanged;
  final ValueChanged<DateTime>? onToDateChanged;
  final ValueChanged<String>? onStartTimeChanged;
  final ValueChanged<String>? onEndTimeChanged;

  const PermissionDetailsCard({
    super.key,
    required this.type,
    required this.fromDate,
    required this.toDate,
    required this.startTime,
    required this.endTime,
    required this.reasonField,
    required this.onTypeChanged,
    required this.onFromDateChanged,
    required this.onToDateChanged,
    required this.onStartTimeChanged,
    required this.onEndTimeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return FormSectionCard(
      title: 'Permission details',
      children: [
        DropdownField(
          label: 'Permission Type',
          options: permissionTypes,
          value: type,
          onChanged: onTypeChanged,
        ),
        TwoColumns(
          left: DateField(
            label: 'Start Date',
            value: fromDate,
            onChanged: onFromDateChanged,
          ),
          right: TimeField(
            label: 'Start Time',
            value: startTime,
            onChanged: onStartTimeChanged,
          ),
        ),
        TwoColumns(
          left: DateField(
            label: 'End Date',
            value: toDate ?? fromDate,
            onChanged: onToDateChanged,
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
