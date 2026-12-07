import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/employee.dart';
import '../core/cache.dart';
import '../core/service_providers.dart';

final currentEmployeeProvider = FutureProvider.autoDispose<Employee>((ref) {
  ref.cacheFor(listCacheDuration);
  return ref.watch(employeeServiceProvider).fetchCurrentEmployee();
});

final approversProvider = FutureProvider.autoDispose<List<String>>((ref) async {
  ref.cacheFor(listCacheDuration);
  final meFuture = ref.watch(currentEmployeeProvider.future);
  final allFuture = ref.watch(employeeServiceProvider).fetchApprovers();
  final me = await meFuture;
  final all = await allFuture;
  return all.where((name) => name != me.name).toList();
});

/// Frappe: only types with an allocation, plus LWP.
final leaveTypesProvider = FutureProvider.autoDispose<List<String>>((ref) {
  ref.cacheFor(listCacheDuration);
  return ref.watch(employeeServiceProvider).fetchLeaveTypes();
});
