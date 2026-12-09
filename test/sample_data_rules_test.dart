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
}
