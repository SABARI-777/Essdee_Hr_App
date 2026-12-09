import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/services.dart';

/// All services; main.dart overrides the set, tests override single services.
final appServicesProvider = Provider<AppServices>((ref) => AppServices.sample());

final authServiceProvider = Provider<AuthService>((ref) => ref.watch(appServicesProvider).auth);
final employeeServiceProvider = Provider<EmployeeService>((ref) => ref.watch(appServicesProvider).employee);
final requestServiceProvider = Provider<RequestService>((ref) => ref.watch(appServicesProvider).requests);
final attendanceServiceProvider = Provider<AttendanceService>((ref) => ref.watch(appServicesProvider).attendance);
final evaluationServiceProvider = Provider<EvaluationService>((ref) => ref.watch(appServicesProvider).evaluation);
final pushServiceProvider = Provider<PushService>((ref) => ref.watch(appServicesProvider).push);

final pushReceivedProvider = StreamProvider<int>((ref) {
  var count = 0;
  return ref.watch(pushServiceProvider).foregroundMessages.map((_) => ++count);
});

/// Each tap is new, even on the same push, so the count keeps them apart.
final pushOpenedProvider = StreamProvider<(int, Map<String, dynamic>)>((ref) {
  var count = 0;
  return ref.watch(pushServiceProvider).openedMessages.map((data) => (++count, data));
});
final notificationServiceProvider =
    Provider<NotificationService>((ref) => ref.watch(appServicesProvider).notifications);

/// No provider retries: ApiClient already retries safe requests.
Duration? noProviderRetry(int retryCount, Object error) => null;

/// main.dart overrides it with ApiClient.isOffline.
final isOfflineProvider = Provider<ValueListenable<bool>>((ref) => ValueNotifier(false));

/// True only when the build has DEV_USERS: then the login accepts 00000–00009.
final acceptsDevNumbersProvider = Provider<bool>((ref) => false);

/// Checks and installs app updates; null in the browser and with sample data.
final appUpdaterProvider = Provider<AppUpdater?>((ref) => null);
