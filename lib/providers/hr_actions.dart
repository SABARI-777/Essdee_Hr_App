import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/evaluation.dart';
import '../models/hr_request.dart';
import 'attendance_providers.dart';
import 'hr_providers.dart';

/// Things the user can CHANGE (save, approve, mark read...).
///
/// Pattern: 1) ask the repository to change the data,
///          2) `invalidate` the providers that show that data,
///             so every screen watching them fetches the new values.
///
/// Usage from a widget: `await HrActions(ref).saveRequest(request);`
class HrActions {
  final WidgetRef ref;
  const HrActions(this.ref);

  void _refreshRequests() {
    ref.invalidate(myRequestsProvider); // myPendingRequestsProvider follows
    ref.invalidate(teamRequestsProvider);
    ref.invalidate(requestHistoryProvider); // every open history list
    ref.invalidate(notificationsProvider);
    ref.invalidate(unreadNotificationCountProvider);
    ref.invalidate(monthAttendanceProvider); // approved leave / punch changes attendance
  }

  void _refreshNotifications() {
    ref.invalidate(notificationsProvider);
    ref.invalidate(unreadNotificationCountProvider);
  }

  Future<void> saveRequest(HrRequest request) async {
    await ref.read(hrRepositoryProvider).saveRequest(request);
    _refreshRequests();
  }

  Future<void> reviewRequest(String id, RequestStatus decision) async {
    await ref.read(hrRepositoryProvider).reviewRequest(id, decision);
    _refreshRequests();
  }

  Future<void> markNotificationRead(String id) async {
    await ref.read(hrRepositoryProvider).markNotificationRead(id);
    _refreshNotifications();
  }

  Future<void> markAllNotificationsRead() async {
    await ref.read(hrRepositoryProvider).markAllNotificationsRead();
    _refreshNotifications();
  }

  Future<void> saveEvaluation(Evaluation evaluation) async {
    await ref.read(hrRepositoryProvider).saveEvaluation(evaluation);
    ref.invalidate(evaluationProvider);
  }

  /// End the server session, then drop everything cached for this user.
  /// The local cleanup always runs, even when the server can't be reached.
  Future<void> logOut() async {
    try {
      await ref.read(authRepositoryProvider).logout();
    } finally {
      clearUserData();
    }
  }

  /// Drop everything cached for the previous user, so the next login
  /// (maybe another employee) fetches fresh data. Also called after login,
  /// because the last session may have expired instead of logging out.
  void clearUserData() {
    ref.read(hrRepositoryProvider).clearSession();
    ref.invalidate(currentEmployeeProvider);
    ref.invalidate(approversProvider);
    ref.invalidate(leaveTypesProvider);
    ref.invalidate(evaluationProvider);
    ref.invalidate(monthAttendanceProvider);
    _refreshRequests();
  }
}
