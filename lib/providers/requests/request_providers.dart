import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/hr_request.dart';
import '../../models/request_history_query.dart';
import '../attendance/attendance_providers.dart';
import '../core/paged.dart';
import '../core/service_providers.dart';
import '../notifications/notification_providers.dart';

final myRequestsProvider = FutureProvider<List<HrRequest>>((ref) {
  return ref.watch(requestServiceProvider).fetchMyRequests();
});

final myPendingRequestsProvider = FutureProvider<List<HrRequest>>((ref) async {
  final requests = await ref.watch(myRequestsProvider.future);
  return requests.where((r) => r.status == RequestStatus.pending).toList();
});

final teamRequestsProvider = FutureProvider<List<HrRequest>>((ref) {
  return ref.watch(requestServiceProvider).fetchTeamRequests();
});

/// Approved / rejected lists, paged 20 at a time; freed when the screen closes.
final requestHistoryProvider = AsyncNotifierProvider.autoDispose
    .family<RequestHistoryNotifier, PagedState<HrRequest>, RequestHistoryQuery>(RequestHistoryNotifier.new);

class RequestHistoryNotifier extends PagedNotifier<HrRequest> {
  final RequestHistoryQuery query;

  RequestHistoryNotifier(this.query);

  @override
  Future<PageResult<HrRequest>> fetchPage({required int start, required int limit}) =>
      ref.read(requestServiceProvider).fetchRequestHistory(query, start: start, limit: limit);
}

final requestByIdProvider = FutureProvider.family<HrRequest?, String>((ref, id) async {
  final mineFuture = ref.watch(myRequestsProvider.future);
  final teamFuture = ref.watch(teamRequestsProvider.future);
  final mine = await mineFuture;
  final team = await teamFuture;
  for (final r in [...mine, ...team]) {
    if (r.id == id) return r;
  }
  return null;
});

class RequestActions {
  final WidgetRef ref;
  const RequestActions(this.ref);

  Future<void> saveRequest(HrRequest request) async {
    await ref.read(requestServiceProvider).saveRequest(request);
    refreshRequests(ref);
  }

  Future<void> reviewRequest(String id, RequestStatus decision) async {
    await ref.read(requestServiceProvider).reviewRequest(id, decision);
    await ref.read(notificationServiceProvider).markNotificationRead('approval:$id');
    refreshRequests(ref);
  }
}

void refreshRequests(WidgetRef ref) {
  ref.invalidate(myRequestsProvider); // myPendingRequestsProvider follows
  ref.invalidate(teamRequestsProvider);
  ref.invalidate(requestHistoryProvider);
  ref.invalidate(monthAttendanceProvider); // approved leave / punch changes attendance
  refreshNotifications(ref);
}
