import 'dart:async';

import 'package:essdee_hr/services/services.dart';

/// Runs before every test file: the sample data keeps the dates the tests were written for.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  SampleData.today = DateTime(2026, 11, 20);
  await testMain();
}
