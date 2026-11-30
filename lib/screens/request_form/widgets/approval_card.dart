import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import '../../../utils/formatters.dart';
import '../../../widgets/widgets.dart';

/// Approver picker, plus posting date and status for an existing request.
class ApprovalCard extends StatelessWidget {
  final RequestCategory category;
  final List<String> approvers;
  final String? approver;
  final HrRequest? existing;
  final ValueChanged<String>? onApproverChanged;

  const ApprovalCard({
    super.key,
    required this.category,
    required this.approvers,
    required this.approver,
    required this.existing,
    required this.onApproverChanged,
  });

  @override
  Widget build(BuildContext context) {
    final request = existing;
    // Make sure the saved approver is in the list even if it's not "mine".
    final options = {...approvers, ?approver}.toList();
    return FormSectionCard(
      title: 'Approval',
      children: [
        DropdownField(
          label: category == RequestCategory.permission
              ? 'Approver'
              : '${category.approverPrefix} Approver Name',
          required: false,
          options: options,
          value: approver,
          onChanged: onApproverChanged,
        ),
        if (request != null) ...[
          ReadOnlyField(
            label: 'Posting Date',
            value: request.postingDate == null ? '—' : formatNumericDate(request.postingDate!),
          ),
          FieldLabel(text: 'Status', child: StatusBadge(status: request.status)),
        ],
      ],
    );
  }
}
