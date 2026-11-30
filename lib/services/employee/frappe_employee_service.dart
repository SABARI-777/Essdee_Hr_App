import 'package:flutter/foundation.dart';

import '../../models/employee.dart';
import '../core/api_client.dart';
import '../core/frappe_session.dart';
import '../core/frappe_values.dart';
import 'employee_service.dart';

class FrappeEmployeeService implements EmployeeService {
  final FrappeSession session;

  FrappeEmployeeService(this.session);

  ApiClient get _api => session.api;

  @override
  void clearSession() => session.clear();

  @override
  Future<Employee> fetchCurrentEmployee() async {
    final me = await session.me();
    final results = await Future.wait([
      _api.getDoc('Employee', me.employeeId),
      _api.getList('Employee Checkin',
          fields: ['time'], filters: [['employee', '=', me.employeeId]], orderBy: 'time desc', limit: 1),
      session.loadApprovers(),
    ]);
    final doc = results[0] as Map<String, dynamic>;
    final checkins = results[1] as List<Map<String, dynamic>>;
    final image = doc['image'] as String?;
    return Employee(
      id: me.employeeId,
      name: me.name,
      designation: doc['designation'] as String? ?? '',
      lastPunch: checkins.isEmpty ? null : DateTime.parse(checkins.first['time'] as String),
      company: doc['company'] as String? ?? '',
      department: doc['department'] as String? ?? '',
      reportingManager: session.approverNames[results[2]] ?? '',
      workLocation: doc['branch'] as String? ?? '',
      email: doc['company_email'] as String? ?? doc['personal_email'] as String?,
      phone: doc['cell_number'] as String?,
      emergencyContact: doc['emergency_phone_number'] as String?,
      dateOfJoining: DateTime.tryParse(doc['date_of_joining'] as String? ?? ''),
      photo: image == null || image.isEmpty ? null : await _downloadPhoto(image),
    );
  }

  /// A missing photo file should not break the whole profile.
  Future<Uint8List?> _downloadPhoto(String url) async {
    try {
      return await _api.download(url);
    } on ApiException catch (e) {
      debugPrint('Could not load profile photo $url: $e');
      return null;
    }
  }

  /// The employee's default approver (from the server) comes first, so the
  /// form picks it.
  @override
  Future<List<String>> fetchApprovers() async {
    final defaultId = await session.loadApprovers();
    final names = session.approverNames;
    final defaultName = names[defaultId];
    return [?defaultName, ...names.values.where((name) => name != defaultName)];
  }

  /// hrms.api.get_leave_types: leave types with an allocation for me today,
  /// plus "Leave Without Pay" types (those need no allocation).
  @override
  Future<List<String>> fetchLeaveTypes() async {
    final me = await session.me();
    final types = await _api.get('hrms.api.get_leave_types',
        {'employee': me.employeeId, 'date': frappeDate(DateTime.now())}) as List;
    return types.cast<String>();
  }
}
