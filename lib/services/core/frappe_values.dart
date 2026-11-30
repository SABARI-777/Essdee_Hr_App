/// Frappe Date "2026-10-22" -> DateTime (null when missing or not a date).
DateTime? parseFrappeDate(Object? value) => value is String ? DateTime.tryParse(value) : null;

/// DateTime -> Frappe Date "2026-10-22".
String? frappeDate(DateTime? d) => d?.toIso8601String().substring(0, 10);

/// Frappe Time "9:05:00" / "09:05:00.000000" or Datetime "2026-10-22 09:05:00"
/// -> app time "09:05".
String? hhmm(Object? value) {
  if (value is! String || value.isEmpty) return null;
  final time = value.split(' ').last.split(':');
  if (time.length < 2) return null;
  return '${time[0].padLeft(2, '0')}:${time[1]}';
}
