import 'package:essdee_hr/services/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final pinned = SampleData.today;
  tearDown(() => SampleData.today = pinned);

  test('the samples keep the dates they were written for on 20 Nov 2026', () {
    expect(SampleData.date(11, 20), DateTime(2026, 11, 20));
    expect(SampleData.date(10, 21, 13, 50), DateTime(2026, 10, 21, 13, 50));
  });

  for (final today in [DateTime(2026, 12, 9), DateTime(2027, 3, 1), DateTime(2028, 2, 29), DateTime(2026, 6, 10)]) {
    test('on ${today.toIso8601String().substring(0, 10)} the samples are recent and Sundays stay Sundays', () {
      SampleData.today = today;

      final sampleToday = SampleData.date(11, 20);
      expect(sampleToday.isAfter(today), isFalse);
      expect(today.difference(sampleToday).inDays, lessThan(7));
      expect(sampleToday.weekday, DateTime.friday); // 20 Nov 2026 was a Friday
      expect(SampleData.date(10, 4).weekday, DateTime.sunday); // noted "Sunday" in the attendance
      expect(SampleData.date(10, 25).weekday, DateTime.sunday);

      final requests = SampleData().requests;
      expect(requests.every((r) => !r.fromDate.isAfter(today)), isTrue);
      expect(requests.map((r) => r.fromDate).reduce((a, b) => a.isAfter(b) ? a : b).isAfter(today.subtract(const Duration(days: 60))),
          isTrue, reason: 'the newest request is within two months');
    });
  }
}
