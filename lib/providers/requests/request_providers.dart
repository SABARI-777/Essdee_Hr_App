import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/hr_request.dart';
import '../../models/request_history_query.dart';
import '../attendance/attendance_providers.dart';
import '../core/paged.dart';
import '../core/service_providers.dart';
import '../notifications/notification_providers.dart';

/// All requests I created (any status).
final myRequestsProvider = FutureProvider<List<HrRequest>>((ref) {
  return ref.watch(requestServiceProvider).fetchMyRequests();
});

/// My requests that are still Pending -> shown as "Your Drafts" on home.
final myPendingRequestsProvider = FutureProvider<List<HrRequest>>((ref) async {
  final requests = await ref.watch(myRequestsProvider.future);
  return requests.where((r) => r.status == RequestStatus.pending).toList();
});

/// Other employees' requests where I am the approver.
final teamRequestsProvider = FutureProvider<List<HrRequest>>((ref) {
  return ref.watch(requestServiceProvider).fetchTeamRequests();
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
      ref.read(requestServiceProvider).fetchRequestHistory(query, start: start, limit: limit);
}

/// Find one request by id (mine or my team's). null if it no longer exists.
final requestByIdProvider = FutureProvider.family<HrRequest?, String>((ref, id) async {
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

/// Request changes: ask the service, then refresh every screen showing requests.
/// Usage from a widget: `await RequestActions(ref).saveRequest(request);`
class RequestActions {
  final WidgetRef ref;
  const RequestActions(this.ref);

  Future<void> saveRequest(HrRequest request) async {
    await ref.read(requestServiceProvider).saveRequest(request);
    refreshRequests(ref);
  }

  Future<void> reviewRequest(String id, RequestStatus decision) async {
    await ref.read(requestServiceProvider).reviewRequest(id, decision);
    // The "needs your approval" notification is done now.
    await ref.read(notificationServiceProvider).markNotificationRead('approval:$id');
    refreshRequests(ref);
  }
}

void refreshRequests(WidgetRef ref) {
  ref.invalidate(myRequestsProvider); // myPendingRequestsProvider follows
  ref.invalidate(teamRequestsProvider);
  ref.invalidate(requestHistoryProvider); // every open history list
  ref.invalidate(monthAttendanceProvider); // approved leave / punch changes attendance
  refreshNotifications(ref);
}
