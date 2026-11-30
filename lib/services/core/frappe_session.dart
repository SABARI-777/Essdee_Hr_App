import 'api_client.dart';

/// Who is logged in. Loaded once per login from hrms.api.get_current_employee_info.
class FrappeUser {
  final String employeeId; // Employee.name, e.g. "HR-EMP-00012"
  final String userId; // User.name, e.g. "emp+9876543210@essdee.fit"
  final String name; // Employee.employee_name, shown in the UI
  const FrappeUser(this.employeeId, this.userId, this.name);
}

/// Login-scoped state shared by the Frappe services: the current user and
/// the approver names. [clear] drops it on logout.
class FrappeSession {
  final ApiClient api;

  FrappeSession(this.api);

  FrappeUser? _user;
  final Map<String, String> _approverNames = {}; // User id -> full name

  Map<String, String> get approverNames => Map.unmodifiable(_approverNames);

  void clear() {
    _user = null;
    _approverNames.clear();
  }

  Future<FrappeUser> me() async {
    final cached = _user;
    if (cached != null) return cached;
    final info = await api.get('hrms.api.get_current_employee_info') as Map<String, dynamic>?;
    final (employeeId, userId) = (info?['name'], info?['user_id']);
    if (employeeId is! String || userId is! String) {
      throw const ApiException('No active Employee is linked to this login');
    }
    return _user = FrappeUser(employeeId, userId, info?['employee_name'] as String? ?? employeeId);
  }

  /// essdee_attendance.api.get_permission_approval_details -> department
  /// leave approvers. Returns the default approver's User id.
  Future<String?> loadApprovers() async {
    final me = await this.me();
    final details = await api.get('essdee_attendance.api.get_permission_approval_details',
        {'employee': me.employeeId}) as Map<String, dynamic>;
    for (final a in (details['department_approvers'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      final id = a['name'];
      if (id is! String) continue;
      if (id == me.userId) continue; // nobody approves their own request
      final name = a['full_name'] as String? ?? id;
      // The UI works with names, so a name must point to ONE user. When it is
      // my own name or another approver's, add the user id to tell them apart.
      final isTaken = name == me.name ||
          _approverNames.entries.any((entry) => entry.key != id && entry.value == name);
      _approverNames[id] = isTaken ? '$name ($id)' : name;
    }
    return details['approver'] as String?;
  }

  Future<void> ensureApprovers() async {
    if (_approverNames.isEmpty) await loadApprovers();
  }

  /// User id -> name shown in the UI (null when unknown).
  String? approverName(String userId) => userId == _user?.userId ? _user!.name : _approverNames[userId];

  String approverId(String name) {
    for (final entry in _approverNames.entries) {
      if (entry.value == name) return entry.key;
    }
    throw ApiException('Unknown approver "$name"');
  }
}
