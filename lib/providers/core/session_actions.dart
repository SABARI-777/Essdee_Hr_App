import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../employee/employee_providers.dart';
import '../evaluation/evaluation_providers.dart';
import '../requests/request_providers.dart';
import 'service_providers.dart';

class SessionActions {
  final WidgetRef ref;
  const SessionActions(this.ref);

  /// The local cleanup always runs, even when the server can't be reached.
  Future<void> logOut() async {
    await ref.read(pushServiceProvider).stop(); // needs the session, so before logout
    try {
      await ref.read(authServiceProvider).logout();
    } finally {
      clearUserData();
    }
  }

  void onLoggedIn() {
    clearUserData();
    unawaited(ref.read(pushServiceProvider).start());
  }

  /// Also called after login, since the last session may have expired without a logout.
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
