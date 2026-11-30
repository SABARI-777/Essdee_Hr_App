import '../../models/employee.dart';
import '../../models/hr_request.dart';
import '../core/sample_data.dart';

abstract interface class EmployeeService {
  Future<Employee> fetchCurrentEmployee();

  Future<List<String>> fetchApprovers();

  Future<List<String>> fetchLeaveTypes();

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
