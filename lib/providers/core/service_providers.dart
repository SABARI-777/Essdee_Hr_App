import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/services.dart';

/// All services together. Default = sample data; main.dart overrides the
/// whole set, tests override single services.
final appServicesProvider = Provider<AppServices>((ref) => AppServices.sample());

final authServiceProvider = Provider<AuthService>((ref) => ref.watch(appServicesProvider).auth);
final employeeServiceProvider = Provider<EmployeeService>((ref) => ref.watch(appServicesProvider).employee);
final requestServiceProvider = Provider<RequestService>((ref) => ref.watch(appServicesProvider).requests);
final attendanceServiceProvider = Provider<AttendanceService>((ref) => ref.watch(appServicesProvider).attendance);
final evaluationServiceProvider = Provider<EvaluationService>((ref) => ref.watch(appServicesProvider).evaluation);
final notificationServiceProvider =
    Provider<NotificationService>((ref) => ref.watch(appServicesProvider).notifications);

/// ProviderScope retry policy: never. Riverpod 3 retries failed providers
/// about 10 times by default; ApiClient already retries safe requests, so
/// that would send ~30 requests per failure and hide errors for seconds.
Duration? noProviderRetry(int retryCount, Object error) => null;

/// True while the server cannot be reached. Sample data is never offline;
/// main.dart overrides it with ApiClient.isOffline.
final isOfflineProvider = Provider<ValueListenable<bool>>((ref) => ValueNotifier(false));
