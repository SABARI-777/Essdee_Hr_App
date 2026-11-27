import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import '../data/hr_repository.dart';
import '../models/employee.dart';
import '../models/evaluation.dart';
import '../models/hr_notification.dart';
import '../models/hr_request.dart';
import '../models/request_history_query.dart';
import 'paged.dart';

/// One shared repository object for the whole app.
/// Default = sample data. main.dart overrides it with FrappeHrRepository
/// when API_BASE_URL is given; tests override it with fakes.
final hrRepositoryProvider = Provider<HrRepository>((ref) => HrRepository());

/// Login (send / verify OTP, logout). Same override rule as above.
final authRepositoryProvider = Provider<AuthRepository>((ref) => const AuthRepository());

/// ProviderScope retry policy: never. Riverpod 3 retries failed providers
/// about 10 times by default; ApiClient already retries safe requests, so
/// that would send ~30 requests per failure and hide errors for seconds.
Duration? noProviderRetry(int retryCount, Object error) => null;

/// True while the server cannot be reached. Sample data is never offline;
/// main.dart overrides it with ApiClient.isOffline.
final isOfflineProvider = Provider<ValueListenable<bool>>((ref) => ValueNotifier(false));

/// The logged-in employee (name for greeting, initial for avatar).
final currentEmployeeProvider = FutureProvider<Employee>((ref) {
  return ref.watch(hrRepositoryProvider).fetchCurrentEmployee();
});

/// Approver dropdown options (without myself).
final approversProvider = FutureProvider<List<String>>((ref) async {
  // Start both requests together (parallel), then wait for both.
  final meFuture = ref.watch(currentEmployeeProvider.future);
  final allFuture = ref.watch(hrRepositoryProvider).fetchApprovers();
  final me = await meFuture;
  final all = await allFuture;
  return all.where((name) => name != me.name).toList();
});

/// Leave Type dropdown options (Frappe: only types with an allocation + LWP).
final leaveTypesProvider = FutureProvider<List<String>>((ref) {
  return ref.watch(hrRepositoryProvider).fetchLeaveTypes();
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

/// Full approved / rejected lists, loaded 20 at a time (infinite scroll).
/// One list per query; leaving the screen frees it.
final requestHistoryProvider = AsyncNotifierProvider.autoDispose
    .family<RequestHistoryNotifier, PagedState<HrRequest>, RequestHistoryQuery>(RequestHistoryNotifier.new);

class RequestHistoryNotifier extends PagedNotifier<HrRequest> {
  final RequestHistoryQuery query;

  RequestHistoryNotifier(this.query);

  @override
  Future<PageResult<HrRequest>> fetchPage({required int start, required int limit}) =>
      ref.read(hrRepositoryProvider).fetchRequestHistory(query, start: start, limit: limit);
}

/// Find one request by id (mine or my team's). null if it no longer exists.
final requestByIdProvider =
    FutureProvider.family<HrRequest?, String>((ref, id) async {
  // Start both requests together (parallel), then wait for both.
  final mineFuture = ref.watch(myRequestsProvider.future);
  final teamFuture = ref.watch(teamRequestsProvider.future);
  final mine = await mineFuture;
  final team = await teamFuture;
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
