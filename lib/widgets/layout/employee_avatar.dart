import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../models/employee.dart';

/// Round avatar: the profile photo if there is one, else the first letter.
/// Used in the top bar (small) and on the Profile page (big).
class EmployeeAvatar extends StatelessWidget {
  final Employee? employee; // null while loading
  final double radius;

  const EmployeeAvatar({super.key, required this.employee, this.radius = 17});

  @override
  Widget build(BuildContext context) {
    final photo = employee?.photo;
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.accent,
      // Image.memory works on every platform (Android, iOS, web, desktop).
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
