import 'attendance/attendance_service.dart';
import 'attendance/frappe_attendance_service.dart';
import 'auth/auth_service.dart';
import 'auth/frappe_auth_service.dart';
import 'core/api_client.dart';
import 'core/frappe_session.dart';
import 'core/hr_storage.dart';
import 'core/sample_data.dart';
import 'employee/employee_service.dart';
import 'employee/frappe_employee_service.dart';
import 'evaluation/evaluation_service.dart';
import 'evaluation/frappe_evaluation_service.dart';
import 'notifications/frappe_notification_service.dart';
import 'notifications/notification_service.dart';
import 'requests/frappe_request_service.dart';
import 'requests/request_service.dart';
import 'push/push_service.dart';

/// Every service the app uses, built together so they share one backend.
class AppServices {
  final AuthService auth;
  final EmployeeService employee;
  final RequestService requests;
  final AttendanceService attendance;
  final EvaluationService evaluation;
  final NotificationService notifications;
  final PushService push;

  const AppServices({
    required this.auth,
    required this.employee,
    required this.requests,
    required this.attendance,
    required this.evaluation,
    required this.notifications,
    this.push = const NoPushService(),
  });

  /// The same services with another login (the review demo wraps it).
  AppServices withAuth(AuthService auth) => AppServices(
        auth: auth,
        employee: employee,
        requests: requests,
        attendance: attendance,
        evaluation: evaluation,
        notifications: notifications,
        push: push,
      );

  /// Sample data, no server. With [storage], changes survive a restart.
  factory AppServices.sample({HrStorage? storage}) {
    final data = SampleData(storage: storage);
    return AppServices(
      auth: const SampleAuthService(),
      employee: SampleEmployeeService(data),
      requests: SampleRequestService(data),
      attendance: const SampleAttendanceService(),
      evaluation: SampleEvaluationService(data),
      notifications: SampleNotificationService(data),
    );
  }

  /// Frappe + hrms + essdee_attendance behind [api].
  factory AppServices.frappe(ApiClient api, {HrStorage? storage, Map<String, String> devUsers = const {}}) {
    final session = FrappeSession(api);
    final requests = FrappeRequestService(session);
    final evaluation = FrappeEvaluationService(session);
    return AppServices(
      auth: FrappeAuthService(api, devUsers: devUsers),
      employee: FrappeEmployeeService(session),
      requests: requests,
      attendance: FrappeAttendanceService(session),
      evaluation: evaluation,
      notifications: FrappeNotificationService(session, requests: requests, evaluations: evaluation, storage: storage),
      push: FcmPushService.forPlatform(api),
    );
  }
}
