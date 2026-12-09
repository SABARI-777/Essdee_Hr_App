import 'package:essdee_hr/models/models.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the demo data follows the request rules: no clashes between anyone\'s own requests', () {
    final requests = SampleData().requests;
    final clashes = [
      for (final request in requests)
        if (findConflict(request, requests.where((r) => r.employeeId == request.employeeId)) case final why?)
          '${request.id} (${request.employee}, ${request.category.name} ${request.fromDate}): $why',
    ];
    expect(clashes, isEmpty, reason: clashes.join('\n'));
  });

  test('demo permissions, miss punches and comp offs are never in the future', () {
    final today = DateTime(SampleData.today.year, SampleData.today.month, SampleData.today.day);
    final future = [
      for (final r in SampleData().requests)
        if (r.category != RequestCategory.leave &&
            [r.fromDate, ?r.toDate, ?r.workedDate].any((day) => day.isAfter(today)))
          r.id,
    ];
    expect(future, isEmpty);
  });
}

