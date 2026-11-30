import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../employee/employee_providers.dart';
import '../evaluation/evaluation_providers.dart';
import '../requests/request_providers.dart';
import 'service_providers.dart';

/// Logout and the cleanup between two users.
class SessionActions {
  final WidgetRef ref;
  const SessionActions(this.ref);

  /// End the server session, then drop everything cached for this user.
  /// The local cleanup always runs, even when the server can't be reached.
  Future<void> logOut() async {
    try {
      await ref.read(authServiceProvider).logout();
    } finally {
      clearUserData();
    }
  }

  /// Drop everything cached for the previous user, so the next login
  /// (maybe another employee) fetches fresh data. Also called after login,
  /// because the last session may have expired instead of logging out.
  void clearUserData() {
    ref.read(employeeServiceProvider).clearSession();
    ref.read(requestServiceProvider).clearSession();
    ref.read(attendanceServiceProvider).clearSession();
    ref.read(evaluationServiceProvider).clearSession();
    ref.invalidate(currentEmployeeProvider);
    ref.invalidate(approversProvider);
    ref.invalidate(leaveTypesProvider);
    ref.invalidate(evaluationProvider);
    refreshRequests(ref);
  }
}
