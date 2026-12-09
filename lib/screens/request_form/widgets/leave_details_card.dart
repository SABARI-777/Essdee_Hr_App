import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../constants/app_colors.dart';
import '../../../models/models.dart';
import '../../../providers/employee/employee_providers.dart';
import '../../../utils/formatters.dart';
import '../../../widgets/widgets.dart';

/// Null callbacks disable fields.
class LeaveDetailsCard extends ConsumerWidget {
  final String? type;
  final DateTime? fromDate;
  final DateTime? toDate;
  final bool halfDay;
  final DateTime? halfDayDate;
  final Widget reasonField;
  final ValueChanged<String>? onTypeChanged;
  final ValueChanged<DateTime>? onFromDateChanged;
  final ValueChanged<DateTime>? onToDateChanged;
  final ValueChanged<bool?>? onHalfDayChanged;
  final ValueChanged<DateTime>? onHalfDayDateChanged;

  const LeaveDetailsCard({
    super.key,
    required this.type,
    required this.fromDate,
    required this.toDate,
    required this.halfDay,
    required this.halfDayDate,
    required this.reasonField,
    required this.onTypeChanged,
    required this.onFromDateChanged,
    required this.onToDateChanged,
    required this.onHalfDayChanged,
    required this.onHalfDayDateChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = leaveDays(fromDate, toDate ?? fromDate, halfDay) ?? 0;
    final leaveTypes = ref.watch(leaveTypesProvider);
    final types = leaveTypes.value ?? const <String>[];
    return FormSectionCard(
      title: 'Leave details',
      children: [
        DropdownField(
          label: 'Leave Type',
          // Keep a saved type selectable even if it has no allocation now.
          options: [...types, if (type != null && !types.contains(type)) type!],
          value: type,
          onChanged: onTypeChanged,
          iconFor: leaveTypeIcon,
        ),
        if (leaveTypes.isLoading)
          const Text('Loading leave types…', style: TextStyle(fontSize: 12, color: AppColors.muted))
        else if (leaveTypes.hasError)
          Row(
            children: [
              Expanded(
                child: Text(
                  readableError(leaveTypes.error!, "Couldn't load leave types."),
                  style: const TextStyle(fontSize: 12, color: AppColors.bad),
                ),
              ),
              LinkButton('Retry', onPressed: () => ref.invalidate(leaveTypesProvider)),
            ],
          ),
        TwoColumns(
          left: DateField(
            label: 'From Date',
            value: fromDate,
            onChanged: onFromDateChanged,
          ),
          right: DateField(
            label: 'To Date',
            value: toDate ?? fromDate,
            onChanged: onToDateChanged,
          ),
        ),
        CheckboxListTile(
          value: halfDay,
          onChanged: onHalfDayChanged,
          title: const Text('Half day', style: TextStyle(fontSize: 13)),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          dense: true,
        ),
        if (halfDay)
          DateField(
            label: 'Half day date',
            value: halfDayDate ?? fromDate,
            onChanged: onHalfDayDateChanged,
          ),
        ReadOnlyField(label: 'Total Leave Days', value: formatDays(total)),
        reasonField,
      ],
    );
  }
}

/// Icon for a leave type name (types come from the server, so match words).
IconData leaveTypeIcon(String type) {
  final name = type.toLowerCase();
  if (name.contains('sick') || name.contains('medical')) {
    return Icons.monitor_heart_outlined;
  }
  if (name.contains('without pay') || name.contains('unpaid')) {
    return Icons.account_balance_wallet_outlined;
  }
  if (name.contains('privilege') || name.contains('earned') || name.contains('annual')) {
    return Icons.event_available_outlined;
  }
  if (name.contains('casual')) return Icons.wb_sunny_outlined;
  return Icons.event_note_outlined;
}
