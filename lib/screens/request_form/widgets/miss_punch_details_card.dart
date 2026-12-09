import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import '../../../widgets/widgets.dart';

/// Null callbacks disable fields.
class MissPunchDetailsCard extends StatelessWidget {
  final DateTime? date;
  final String? punchTime;
  final String missedPunch;
  final Widget reasonField;
  final ValueChanged<DateTime>? onDateChanged;
  final ValueChanged<String>? onPunchTimeChanged;
  final ValueChanged<String>? onMissedPunchChanged;

  const MissPunchDetailsCard({
    super.key,
    required this.date,
    required this.punchTime,
    required this.missedPunch,
    required this.reasonField,
    required this.onDateChanged,
    required this.onPunchTimeChanged,
    required this.onMissedPunchChanged,
  });

  @override
  Widget build(BuildContext context) {
    return FormSectionCard(
      title: 'Punch details',
      children: [
        TwoColumns(
          left: DateField(
            label: 'Date of Miss Punch',
            lastDate: DateUtils.dateOnly(DateTime.now()), // today or earlier
            value: date,
            onChanged: onDateChanged,
          ),
          right: TimeField(
            label: 'Punch Time',
            value: punchTime,
            onChanged: onPunchTimeChanged,
          ),
        ),
        DropdownField(
          label: 'Missed Time',
          options: missedPunchOptions,
          value: missedPunch,
          onChanged: onMissedPunchChanged,
          iconFor: (time) => time == 'Check Out' ? Icons.logout_rounded : Icons.login_rounded,
        ),
        reasonField,
      ],
    );
  }
}
