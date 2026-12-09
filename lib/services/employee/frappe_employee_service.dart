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
  void clearSession() {
    session.clear();
    _photo = null;
  }

  /// The last downloaded photo. HR changing it gives a new file URL, so the URL is the key; the same
  /// bytes object also keeps Flutter's image cache from decoding it again.
  (String url, Uint8List bytes)? _photo;

  @override
  Future<Employee> fetchCurrentEmployee() async {
    final me = await session.me();
    final results = await Future.wait([
      _api.getDoc('Employee', me.employeeId),
      _api.getList('Employee Checkin',
          fields: ['time'], filters: [['employee', '=', me.employeeId]], orderBy: 'time desc', limit: 1),
      session.loadApprovers(),
      _hasTeam(me.employeeId),
    ]);
    final doc = results[0] as Map<String, dynamic>;
    final checkins = results[1] as List<Map<String, dynamic>>;
    final image = doc['image'] as String?;
    return Employee(
      id: me.employeeId,
      userId: me.userId,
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
      hasTeam: results[3] as bool,
      photo: image == null || image.isEmpty ? null : await _downloadPhoto(image),
    );
  }

  /// True when an active employee's Reports To is me. Without read access to
  /// other employees there is no team to show; other errors (offline, 5xx) fail
  /// the load so the Team tab is not hidden by a passing network problem.
  Future<bool> _hasTeam(String employeeId) async {
    try {
      final rows = await _api.getList('Employee',
          fields: ['name'],
          filters: [['reports_to', '=', employeeId], ['status', '=', 'Active']],
          limit: 1);
      return rows.isNotEmpty;
    } on ApiException catch (e) {
      if (e.kind != ApiErrorKind.permission) rethrow;
      debugPrint('No permission to see who reports to $employeeId: $e');
      return false;
    }
  }

  /// A missing photo file should not break the whole profile.
  Future<Uint8List?> _downloadPhoto(String url) async {
    if (_photo case (final cachedUrl, final bytes) when cachedUrl == url) return bytes;
    try {
      final bytes = await _api.download(url);
      _photo = (url, bytes);
      return bytes;
    } on ApiException catch (e) {
      debugPrint('Could not load profile photo $url: $e');
      return null;
    }
  }

  /// The default approver comes first, so the form picks it.
  @override
  Future<List<String>> fetchApprovers() async {
    final defaultId = await session.loadApprovers();
    final names = session.approverNames;
    final defaultName = names[defaultId];
    return [?defaultName, ...names.values.where((name) => name != defaultName)];
  }

  /// Leave types allocated to me today, plus "Leave Without Pay" types.
  @override
  Future<List<String>> fetchLeaveTypes() async {
    final me = await session.me();
    final types = await _api.get('hrms.api.get_leave_types',
        {'employee': me.employeeId, 'date': frappeDate(DateTime.now())}) as List;
    return types.cast<String>();
  }
}
