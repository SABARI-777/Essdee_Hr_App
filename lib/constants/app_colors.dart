import 'package:material_ui/material_ui.dart';

/// Palette from the CSS variables in essdee_hr_partners_theme.html.
class AppColors {
  AppColors._();

  static const Color ink = Color(0xFF2A1F26);
  static const Color muted = Color(0xFF7D6B76);
  static const Color accent = Color(0xFF330223);
  static const Color mid = Color(0xFF8E4577);
  static const Color midLine = Color(0xFFD9BDD0);
  static const Color canvas = Color(0xFFFAF5F8);
  static const Color soft = Color(0xFFF5E9F1);
  static const Color field = Color(0xFFFCF8FB);
  static const Color line = Color(0xFFEDE1E8);
  static const Color cardBorder = Color(0xFFF1E6ED);

  static const Color ok = Color(0xFF287250);
  static const Color warn = Color(0xFF956417);
  static const Color bad = Color(0xFFAE4545); // rejected, notification dot
  static const Color disabled = Color(0xFF9CA3AF); // days outside the attendance range

  static const Color cardShadow = Color(0x12330223);
  static const Color navShadow = Color(0x1F330223);
  static const Color menuShadow = Color(0x55330223);
  static const Color dialogShadow = Color(0x33000000);
  static const Color dialogBorder = Color(0xFFEDEDED);
  static const Color dialogDivider = Color(0xFFEEEEEE);
}

/// The login and OTP screens' neutral greys.
class AuthColors {
  AuthColors._();

  static const Color text = Color(0xFF1A1A1A);
  static const Color label = Color(0xFF3A3A3C);
  static const Color hint = Color(0xFF8E8E93);
  static const Color placeholder = Color(0xFFAEAEB2);
  static const Color border = Color(0xFFE5E5EA);
  static const Color fieldFill = Color(0xFFFAFAFC);
  static const Color divider = Color(0xFFF0F0F2);
  static const Color error = Color(0xFFD93025);
}