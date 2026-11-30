const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _twoDigits(int n) => n.toString().padLeft(2, '0');

String formatShortDate(DateTime date) => '${date.day} ${_months[date.month - 1]}';

/// "14:00" or "14:00:00" (Frappe Time field format) -> "02:00 PM"
String formatTime(String? time) {
  if (time == null || time.isEmpty) return '--:--';
  final parts = time.split(':');
  final hour = int.tryParse(parts[0]) ?? 0;
  final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
  final hour12 = hour % 12 == 0 ? 12 : hour % 12;
  return '${_twoDigits(hour12)}:${_twoDigits(minute)} ${hour >= 12 ? 'PM' : 'AM'}';
}

String formatClockTime(DateTime time) {
  final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
  return '${_twoDigits(hour12)}:${_twoDigits(time.minute)} '
      '${time.hour >= 12 ? 'pm' : 'am'}';
}

/// 1 -> "1 day", 0.5 -> "0.5 day", 2.5 -> "2.5 days"
String formatDays(double days) {
  final number =
      days == days.roundToDouble() ? days.toInt().toString() : days.toString();
  return '$number ${days <= 1 ? 'day' : 'days'}';
}

String formatNumericDate(DateTime date) =>
    '${_twoDigits(date.day)}/${_twoDigits(date.month)}/${date.year}';