import 'dart:math';

import '../../models/hr_request.dart';
import '../../models/request_history_query.dart';
import '../core/sample_data.dart';

/// Leave, Permission, Miss Punch and Comp Off requests: mine and my team's.
abstract interface class RequestService {
  /// Requests created by the logged-in employee.
  Future<List<HrRequest>> fetchMyRequests();

  /// Other employees' requests where I am the approver
  /// (pending ones need my review; approved/rejected ones I already reviewed).
  Future<List<HrRequest>> fetchTeamRequests();

  /// One page of finished (approved / rejected) requests, newest first.
  Future<PageResult<HrRequest>> fetchRequestHistory(RequestHistoryQuery query, {required int start, required int limit});

  /// Create (new id) or update (existing id) one of my requests.
  Future<HrRequest> saveRequest(HrRequest request);

  /// Approve or reject a request that is waiting for me.
  Future<void> reviewRequest(String id, RequestStatus decision);

  void clearSession();
}

class SampleRequestService implements RequestService {
  final SampleData data;

  SampleRequestService(this.data);

  @override
  void clearSession() {}

  @override
  Future<List<HrRequest>> fetchMyRequests() async {
    await Future.delayed(SampleData.fakeDelay);
    return data.requests.where((r) => r.employeeId == data.me.id).toList();
  }

  @override
  Future<List<HrRequest>> fetchTeamRequests() async {
    await Future.delayed(SampleData.fakeDelay);
    return data.requests.where((r) => r.employeeId != data.me.id && r.approverId == data.myUserId).toList();
  }

  @override
  Future<PageResult<HrRequest>> fetchRequestHistory(
    RequestHistoryQuery query, {
    required int start,
    required int limit,
  }) async {
    await Future.delayed(SampleData.fakeDelay);
    final matches = data.requests.where((r) => _inHistory(r, query)).toList()
      ..sort((a, b) => b.fromDate.compareTo(a.fromDate));
    final end = min(start + limit, matches.length);
    return PageResult(
      items: matches.sublist(min(start, end), end),
      nextStart: end,
      hasMore: end < matches.length,
    );
  }

  bool _inHistory(HrRequest r, RequestHistoryQuery q) {
    final isMine = r.employeeId == data.me.id;
    final inSource = q.source == RequestHistorySource.mine ? isMine : !isMine && r.approverId == data.myUserId;
    if (!inSource || r.category != q.category || !r.status.isFinal) return false;
    if (q.status != null && r.status != q.status) return false;
    if (q.employeeName != null && r.employee != q.employeeName) return false;
    return (q.from == null || !r.fromDate.isBefore(q.from!)) && (q.to == null || !r.fromDate.isAfter(q.to!));
  }

  @override
  Future<HrRequest> saveRequest(HrRequest request) async {
    await Future.delayed(SampleData.fakeDelay);
    final index = data.requests.indexWhere((r) => r.id == request.id);
    if (index >= 0) {
      data.requests[index] = request;
    } else {
      data.requests.insert(0, request);
    }
    await data.save();
    return request;
  }

  @override
  Future<void> reviewRequest(String id, RequestStatus decision) async {
    await Future.delayed(SampleData.fakeDelay);
    final index = data.requests.indexWhere((r) => r.id == id);
    if (index < 0) throw StateError('Request $id not found');
    data.requests[index] = data.requests[index].copyWith(
      status: decision,
      approvedBy: decision == RequestStatus.approved ? data.me.name : null,
    );
    await data.save();
  }
}
