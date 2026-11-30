import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import '../../../widgets/widgets.dart';

/// Read-only employee, company and department of an existing request.
class EmployeeDetailsCard extends StatelessWidget {
  final HrRequest request;

  const EmployeeDetailsCard({super.key, required this.request});

  @override
  Widget build(BuildContext context) {
    return FormSectionCard(
      title: 'Employee details',
      children: [
        ReadOnlyField(label: 'Employee', value: request.employee),
        ReadOnlyField(label: 'Employee Name', value: request.employee),
        ReadOnlyField(label: 'Company', value: request.company),
        ReadOnlyField(label: 'Department', value: request.department),
      ],
    );
  }
}
