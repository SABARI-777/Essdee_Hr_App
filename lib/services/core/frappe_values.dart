DateTime? parseFrappeDate(Object? value) => value is String ? DateTime.tryParse(value) : null;

String? frappeDate(DateTime? d) => d?.toIso8601String().substring(0, 10);

/// Frappe Time or Datetime -> app time "09:05".
String? hhmm(Object? value) {
  if (value is! String || value.isEmpty) return null;
  final time = value.split(' ').last.split(':');
  if (time.length < 2) return null;
  return '${time[0].padLeft(2, '0')}:${time[1]}';
}
