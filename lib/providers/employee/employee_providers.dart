import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/employee.dart';
import '../core/cache.dart';
import '../core/service_providers.dart';

final currentEmployeeProvider = FutureProvider.autoDispose<Employee>((ref) {
  final service = ref.watch(employeeServiceProvider);
  return ref.cacheFor(listCacheDuration, service.fetchCurrentEmployee);
});

final approversProvider = FutureProvider.autoDispose<List<String>>((ref) {
  final meFuture = ref.watch(currentEmployeeProvider.future);
  final service = ref.watch(employeeServiceProvider);
  return ref.cacheFor(listCacheDuration, () async {
    final (me, all) = await (meFuture, service.fetchApprovers()).wait;
    return all.where((name) => name != me.name).toList();
  });
});

/// Frappe: only types with an allocation, plus LWP.
final leaveTypesProvider = FutureProvider.autoDispose<List<String>>((ref) {
  final service = ref.watch(employeeServiceProvider);
  return ref.cacheFor(listCacheDuration, service.fetchLeaveTypes);
});
