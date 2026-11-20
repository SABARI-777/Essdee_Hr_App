import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/evaluation.dart';
import '../models/hr_request.dart';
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
    ref.invalidate(notificationsProvider);
    ref.invalidate(unreadNotificationCountProvider);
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

  /// New profile photo (or null to remove it). The avatar in the top bar
  /// and on the Profile page both watch currentEmployeeProvider.
  Future<void> updateProfilePhoto(Uint8List? bytes) async {
    await ref.read(hrRepositoryProvider).updateProfilePhoto(bytes);
    ref.invalidate(currentEmployeeProvider);
  }

  Future<void> saveEvaluation(Evaluation evaluation) async {
    await ref.read(hrRepositoryProvider).saveEvaluation(evaluation);
    ref.invalidate(evaluationProvider);
  }
}
