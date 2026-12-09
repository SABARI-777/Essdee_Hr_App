import 'api_client.dart';

/// Who is logged in. Loaded once per login from hrms.api.get_current_employee_info.
class FrappeUser {
  final String employeeId; // Employee.name, e.g. "HR-EMP-00012"
  final String userId; // User.name, e.g. "emp+9876543210@essdee.fit"
  final String name;
  const FrappeUser(this.employeeId, this.userId, this.name);
}

/// Login-scoped state shared by the Frappe services; [clear] drops it on logout.
class FrappeSession {
  final ApiClient api;

  FrappeSession(this.api);

  // Futures, so screens loading at once share one request. A failed one is dropped to try again.
  Future<FrappeUser>? _user;
  FrappeUser? _loadedUser;
  Future<String?>? _approvers; // the last load, done or not
  Future<String?>? _approversInFlight;
  final Map<String, String> _approverNames = {};

  Map<String, String> get approverNames => Map.unmodifiable(_approverNames);

  void clear() {
    _user = null;
    _loadedUser = null;
    _approvers = null;
    _approversInFlight = null;
    _approverNames.clear();
  }

  Future<FrappeUser> me() => _user ??= _shareUntilFailed(_loadMe, () => _user = null);

  Future<FrappeUser> _loadMe() async {
    final info = await api.get('hrms.api.get_current_employee_info') as Map<String, dynamic>?;
    final (employeeId, userId) = (info?['name'], info?['user_id']);
    if (employeeId is! String || userId is! String) {
      throw const ApiException('No active Employee is linked to this login');
    }
    return _loadedUser = FrappeUser(employeeId, userId, info?['employee_name'] as String? ?? employeeId);
  }

  /// Runs [load] once for every caller; [forget] on failure, so the next caller asks again.
  Future<T> _shareUntilFailed<T>(Future<T> Function() load, void Function() forget) {
    final future = load();
    future.ignore(); // each caller still gets the error
    future.then((_) {}, onError: (Object _) => forget());
    return future;
  }

  /// Asks the server again (refresh), unless a load is already on its way; returns my default approver.
  Future<String?> loadApprovers() {
    if (_approversInFlight case final loading?) return loading;
    late final Future<String?> load;
    load = _shareUntilFailed(_fetchApprovers, () {
      if (identical(_approvers, load)) _approvers = null;
    });
    _approvers = _approversInFlight = load;
    load.whenComplete(() => _approversInFlight = null).ignore();
    return load;
  }

  Future<String?> _fetchApprovers() async {
    final me = await this.me();
    final details = await api.get('essdee_attendance.api.get_permission_approval_details',
        {'employee': me.employeeId}) as Map<String, dynamic>;
    for (final a in (details['department_approvers'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      final id = a['name'];
      if (id is! String) continue;
      if (id == me.userId) continue; // nobody approves their own request
      final name = a['full_name'] as String? ?? id;
      // Names must map to one user, so add the user id when a name is taken.
      final isTaken = name == me.name ||
          _approverNames.entries.any((entry) => entry.key != id && entry.value == name);
      _approverNames[id] = isTaken ? '$name ($id)' : name;
    }
    return details['approver'] as String?;
  }

  Future<void> ensureApprovers() => _approvers ?? loadApprovers();

  String? approverName(String userId) => userId == _loadedUser?.userId ? _loadedUser!.name : _approverNames[userId];

  String approverId(String name) {
    for (final entry in _approverNames.entries) {
      if (entry.value == name) return entry.key;
    }
    throw ApiException('Unknown approver "$name"');
  }
}
