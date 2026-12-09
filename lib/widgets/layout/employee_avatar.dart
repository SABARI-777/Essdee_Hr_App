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
    // Decoded at the size drawn, not the photo's full size.
    final pixels = (radius * 2 * MediaQuery.devicePixelRatioOf(context)).ceil();
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.accent,
      foregroundImage: photo == null ? null : ResizeImage(MemoryImage(photo), width: pixels, height: pixels),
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
