import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../models/employee.dart';

class EmployeeAvatar extends StatelessWidget {
  final Employee? employee;
  final double radius;

  const EmployeeAvatar({super.key, required this.employee, this.radius = 17});

  @override
  Widget build(BuildContext context) {
    final photo = employee?.photo;
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.accent,
      foregroundImage: photo == null ? null : MemoryImage(photo),
      child: Text(
        employee?.initial ?? '',
        style: TextStyle(
          fontSize: radius * 0.7,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
  }
}
