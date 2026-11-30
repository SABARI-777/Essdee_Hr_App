import '../../models/employee.dart';
import '../../models/hr_request.dart';
import '../core/sample_data.dart';

/// The logged-in employee and the form options that depend on them.
abstract interface class EmployeeService {
  Future<Employee> fetchCurrentEmployee();

  /// People who can approve requests (the employee can't pick themselves).
  Future<List<String>> fetchApprovers();

  /// Leave types the employee can apply for (dropdown on the leave form).
  Future<List<String>> fetchLeaveTypes();

  /// Forget the logged-in user's cached data (called on logout).
  void clearSession();
}

class SampleEmployeeService implements EmployeeService {
  final SampleData data;

  SampleEmployeeService(this.data);

  @override
  Future<Employee> fetchCurrentEmployee() async {
    await Future.delayed(SampleData.fakeDelay);
    return data.me;
  }

  @override
  Future<List<String>> fetchApprovers() async {
    await Future.delayed(SampleData.fakeDelay);
    return const [SampleData.manager, 'PRIYA', 'ARUN', 'DIVYA'];
  }

  @override
  Future<List<String>> fetchLeaveTypes() async {
    await Future.delayed(SampleData.fakeDelay);
    return leaveTypes;
  }

  @override
  void clearSession() {}
}
