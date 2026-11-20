import 'package:material_ui/material_ui.dart';

/// Colors taken from the CSS variables in essdee_hr.html (:root { --ink ... }).
/// Keeping them in one place means every screen uses the same palette.
class AppColors {
  AppColors._(); // no instances, only static constants

  static const Color ink = Color(0xFF202E41); // main text
  static const Color muted = Color(0xFF65748A); // secondary text
  static const Color accent = Color(0xFF385A85); // brand / primary
  static const Color canvas = Color(0xFFF2F5F9); // page background
  static const Color soft = Color(0xFFE7EDF5); // icon boxes, selected tab
  static const Color line = Color(0xFFE4E9F0); // dividers
  static const Color cardBorder = Color(0xFFEDF0F4);

  // Status colors
  static const Color ok = Color(0xFF287250); // approved
  static const Color warn = Color(0xFF956417); // pending
  static const Color bad = Color(0xFFAE4545); // rejected, notification dot
}