import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../utils/open_file/open_file.dart';
import '../employee/employee_providers.dart';
import '../evaluation/evaluation_providers.dart';
import '../requests/request_providers.dart';
import 'service_providers.dart';

/// Login, logout and a session the server ended; works from widgets and from main.dart.
class SessionActions {
  final ProviderContainer container;

  SessionActions(WidgetRef ref) : container = ProviderScope.containerOf(ref.context, listen: false);

  const SessionActions.of(this.container);

  /// The local cleanup always runs, even when the server can't be reached.
  Future<void> logOut() async {
    await container.read(pushServiceProvider).stop(); // needs the session, so before logout
    try {
      await container.read(authServiceProvider).logout();
    } finally {
      clearUserData();
    }
  }

  /// The server refused the session (token expired or revoked, phone blocked):
  /// the same cleanup as a logout, without the server logout call.
  Future<void> endSession() async {
    try {
      await container.read(pushServiceProvider).stop();
    } finally {
      clearUserData();
    }
  }

  void onLoggedIn() {
    clearUserData();
    unawaited(container.read(pushServiceProvider).start(afterLogin: true));
  }

  /// Also called after login, since the last session may have expired without a logout.
  void clearUserData() {
    container.read(employeeServiceProvider).clearSession();
    container.read(requestServiceProvider).clearSession();
    container.read(attendanceServiceProvider).clearSession();
    container.read(evaluationServiceProvider).clearSession();
    container.invalidate(currentEmployeeProvider);
    container.invalidate(approversProvider);
    container.invalidate(leaveTypesProvider);
    container.invalidate(evaluationProvider);
    refreshRequests(container.invalidate);
    // The last user's photos and opened HR documents.
    PaintingBinding.instance.imageCache.clear();
    unawaited(deleteOpenedFiles());
  }
}
