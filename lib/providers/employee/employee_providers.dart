import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/employee.dart';
import '../core/service_providers.dart';

/// The logged-in employee (name for greeting, initial for avatar).
final currentEmployeeProvider = FutureProvider<Employee>((ref) {
  return ref.watch(employeeServiceProvider).fetchCurrentEmployee();
});

/// Approver dropdown options (without myself).
final approversProvider = FutureProvider<List<String>>((ref) async {
  // Start both requests together (parallel), then wait for both.
  final meFuture = ref.watch(currentEmployeeProvider.future);
  final allFuture = ref.watch(employeeServiceProvider).fetchApprovers();
  final me = await meFuture;
  final all = await allFuture;
  return all.where((name) => name != me.name).toList();
});

/// Leave Type dropdown options (Frappe: only types with an allocation + LWP).
final leaveTypesProvider = FutureProvider<List<String>>((ref) {
  return ref.watch(employeeServiceProvider).fetchLeaveTypes();
});
