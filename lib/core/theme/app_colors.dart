import 'package:material_ui/material_ui.dart';

/// Colors taken from the CSS variables in essdee_hr_partners_theme.html (:root { --ink ... }).
/// Keeping them in one place means every screen uses the same palette.
class AppColors {
  AppColors._(); // no instances, only static constants

  static const Color ink = Color(0xFF2A1F26); // main text
  static const Color muted = Color(0xFF7D6B76); // secondary text
  static const Color accent = Color(0xFF330223); // brand: buttons, headings
  static const Color mid = Color(0xFF8E4577); // icons, links
  static const Color midLine = Color(0xFFD9BDD0); // selected borders
  static const Color canvas = Color(0xFFFAF5F8); // page background
  static const Color soft = Color(0xFFF5E9F1); // icon boxes, selected tab
  static const Color field = Color(0xFFFCF8FB); // input fill, striped rows
  static const Color line = Color(0xFFEDE1E8); // dividers
  static const Color cardBorder = Color(0xFFF1E6ED);

  // Status colors
  static const Color ok = Color(0xFF287250); // approved
  static const Color warn = Color(0xFF956417); // pending
  static const Color bad = Color(0xFFAE4545); // rejected, notification dot
}