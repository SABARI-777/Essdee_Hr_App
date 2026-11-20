import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/hr_repository.dart';
import '../models/employee.dart';
import '../models/evaluation.dart';
import '../models/hr_notification.dart';
import '../models/hr_request.dart';

/// One shared repository object for the whole app.
/// In tests we override this with a fake repository.
final hrRepositoryProvider = Provider<HrRepository>((ref) => HrRepository());

/// The logged-in employee (name for greeting, initial for avatar).
final currentEmployeeProvider = FutureProvider<Employee>((ref) {
  return ref.watch(hrRepositoryProvider).fetchCurrentEmployee();
});

/// Approver dropdown options (without myself).
final approversProvider = FutureProvider<List<String>>((ref) async {
  final me = await ref.watch(currentEmployeeProvider.future);
  final all = await ref.watch(hrRepositoryProvider).fetchApprovers();
  return all.where((name) => name != me.name).toList();
});

// ---------------- Requests ----------------

/// All requests I created (any status).
final myRequestsProvider = FutureProvider<List<HrRequest>>((ref) {
  return ref.watch(hrRepositoryProvider).fetchMyRequests();
});

/// My requests that are still Pending -> shown as "Your Drafts" on home.
final myPendingRequestsProvider = FutureProvider<List<HrRequest>>((ref) async {
  final requests = await ref.watch(myRequestsProvider.future);
  return requests.where((r) => r.status == RequestStatus.pending).toList();
});

/// Other employees' requests where I am the approver.
final teamRequestsProvider = FutureProvider<List<HrRequest>>((ref) {
  return ref.watch(hrRepositoryProvider).fetchTeamRequests();
});

/// Find one request by id (mine or my team's). null if it no longer exists.
final requestByIdProvider =
    FutureProvider.family<HrRequest?, String>((ref, id) async {
  final mine = await ref.watch(myRequestsProvider.future);
  final team = await ref.watch(teamRequestsProvider.future);
  for (final r in [...mine, ...team]) {
    if (r.id == id) return r;
  }
  return null;
});

// ---------------- Notifications ----------------

final notificationsProvider = FutureProvider<List<HrNotification>>((ref) {
  return ref.watch(hrRepositoryProvider).fetchNotifications();
});

/// Count for the red dot on the bell icon.
final unreadNotificationCountProvider = FutureProvider<int>((ref) {
  return ref.watch(hrRepositoryProvider).fetchUnreadNotificationCount();
});

// ---------------- Evaluation ----------------

final evaluationProvider = FutureProvider<Evaluation>((ref) {
  return ref.watch(hrRepositoryProvider).fetchEvaluation();
});
