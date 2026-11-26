import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/attendance_log.dart';

/// Colors for each attendance status (from the attendance.dart prototype).
/// Kept out of the model so the model stays free of UI code.
extension AttendanceStatusStyle on AttendanceStatus {
  Color get textColor => switch (this) {
        AttendanceStatus.present => const Color(0xFF2E8B57),
        AttendanceStatus.absent => const Color(0xFFD9534F),
        AttendanceStatus.halfDay => const Color(0xFFD9822B),
        AttendanceStatus.holiday => AppColors.mid,
        AttendanceStatus.none => const Color(0xFF8E99A8),
      };

  Color get backgroundColor => switch (this) {
        AttendanceStatus.present => const Color(0xFFEAF6EE),
        AttendanceStatus.absent => const Color(0xFFFDECEC),
        AttendanceStatus.halfDay => const Color(0xFFFFF5E6),
        AttendanceStatus.holiday => AppColors.soft,
        AttendanceStatus.none => const Color(0xFFF7F8FA),
      };
}
