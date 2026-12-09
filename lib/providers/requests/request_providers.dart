import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/hr_request.dart';
import '../../models/request_history_query.dart';
import '../attendance/attendance_providers.dart';
import '../core/cache.dart';
import '../core/paged.dart';
import '../core/service_providers.dart';
import '../notifications/notification_providers.dart';

/// My pending and recent requests of one category; loaded only when a screen shows it.
final myRequestsProvider =
    FutureProvider.autoDispose.family<List<HrRequest>, RequestCategory>((ref, category) {
  final service = ref.watch(requestServiceProvider);
  return ref.cacheFor(listCacheDuration, () => service.fetchMyRequests(category: category));
});

/// Drafts of every category, for Home.
final myPendingRequestsProvider = FutureProvider.autoDispose<List<HrRequest>>((ref) async {
  final lists = await Future.wait([
    for (final category in RequestCategory.values) ref.watch(myRequestsProvider(category).future),
  ]);
  return [for (final list in lists) ...list.where((r) => r.status == RequestStatus.pending)];
});

/// Requests of one category where I am the approver.
final teamRequestsProvider =
    FutureProvider.autoDispose.family<List<HrRequest>, RequestCategory>((ref, category) {
  final service = ref.watch(requestServiceProvider);
  return ref.cacheFor(listCacheDuration, () => service.fetchTeamRequests(category: category));
});

/// Approved / rejected lists, paged 20 at a time; freed when the screen closes.
final requestHistoryProvider = AsyncNotifierProvider.autoDispose
    .family<RequestHistoryNotifier, PagedState<HrRequest>, RequestHistoryQuery>(RequestHistoryNotifier.new);

class RequestHistoryNotifier extends PagedNotifier<HrRequest> {
  final RequestHistoryQuery query;

  RequestHistoryNotifier(this.query);

  @override
  Future<PagedState<HrRequest>> build() {
    ref.watch(requestServiceProvider); // demo login switches the service: start again
    return ref.cacheFor(listCacheDuration, super.build);
  }

  @override
  Future<PageResult<HrRequest>> fetchPage({required int start, required int limit}) =>
      ref.read(requestServiceProvider).fetchRequestHistory(query, start: start, limit: limit);

  @override
  Object? idOf(HrRequest item) => item.id;
}

/// Looks in every loaded list first (the id alone doesn't tell the category), then asks
/// the server, since the lists hold only the newest finished requests.
final requestByIdProvider = FutureProvider.autoDispose.family<HrRequest?, String>((ref, id) async {
  // One failing category must not hide a request found in another.
  Future<List<HrRequest>> orNone(Future<List<HrRequest>> list) => list.catchError((Object _) => <HrRequest>[]);
  final lists = await Future.wait([
    for (final category in RequestCategory.values) ...[
      orNone(ref.watch(myRequestsProvider(category).future)),
      orNone(ref.watch(teamRequestsProvider(category).future)),
    ],
  ]);
  for (final list in lists) {
    for (final r in list) {
      if (r.id == id) return r;
    }
  }
  return ref.read(requestServiceProvider).fetchRequest(id);
});

class RequestActions {
  final WidgetRef ref;
  const RequestActions(this.ref);

  // Each reloads only the list it changed; notifications follow the lists they are built from.

  /// A saved request is pending, so only my list of its category changes.
  Future<void> saveRequest(HrRequest request) async {
    try {
      await ref.read(requestServiceProvider).saveRequest(request);
    } finally {
      // The request may be on the server even when an attachment upload failed.
      ref.invalidate(myRequestsProvider(request.category));
    }
  }

  /// Moves it from my team's pending list to the reviewed history. My own requests and
  /// attendance don't change: it is someone else's request.
  Future<void> reviewRequest(HrRequest request, RequestStatus decision) async {
    await ref.read(requestServiceProvider).reviewRequest(request.id, decision);
    await ref.read(notificationServiceProvider).markNotificationRead('approval:${request.id}');
    ref.invalidate(teamRequestsProvider(request.category));
    ref.invalidate(requestHistoryProvider); // only the ones open or just closed reload
  }

  /// Only pending requests can be deleted, so only my list of its category changes.
  Future<void> deleteRequest(HrRequest request) async {
    await ref.read(requestServiceProvider).deleteRequest(request.id);
    ref.invalidate(myRequestsProvider(request.category));
  }
}

void refreshRequests(Invalidate invalidate) {
  invalidate(myRequestsProvider); // myPendingRequestsProvider follows
  invalidate(teamRequestsProvider);
  invalidate(requestHistoryProvider);
  invalidate(monthAttendanceProvider); // approved leave / punch changes attendance
  refreshNotifications(invalidate);
}
