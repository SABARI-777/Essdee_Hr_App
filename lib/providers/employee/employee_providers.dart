import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/employee.dart';
import '../core/service_providers.dart';

final currentEmployeeProvider = FutureProvider<Employee>((ref) {
  return ref.watch(employeeServiceProvider).fetchCurrentEmployee();
});

final approversProvider = FutureProvider<List<String>>((ref) async {
  final meFuture = ref.watch(currentEmployeeProvider.future);
  final allFuture = ref.watch(employeeServiceProvider).fetchApprovers();
  final me = await meFuture;
  final all = await allFuture;
  return all.where((name) => name != me.name).toList();
});

/// Frappe: only types with an allocation, plus LWP.
final leaveTypesProvider = FutureProvider<List<String>>((ref) {
  return ref.watch(employeeServiceProvider).fetchLeaveTypes();
});
