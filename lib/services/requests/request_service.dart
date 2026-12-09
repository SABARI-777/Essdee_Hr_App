import 'dart:math';
import 'dart:typed_data';

import '../../models/hr_request.dart';
import '../../models/request_history_query.dart';
import '../core/sample_data.dart';

abstract interface class RequestService {
  /// My pending and recent requests; every category when [category] is null.
  Future<List<HrRequest>> fetchMyRequests({RequestCategory? category});

  /// Requests where I am the approver, pending and already reviewed; every category when [category] is null.
  Future<List<HrRequest>> fetchTeamRequests({RequestCategory? category});

  Future<PageResult<HrRequest>> fetchRequestHistory(RequestHistoryQuery query, {required int start, required int limit});

  /// My open and approved leaves, permissions and miss punches on any day from [from] to [to],
  /// to check a new request against (findConflict).
  Future<List<HrRequest>> fetchMyRequestsBetween(DateTime from, DateTime to);

  /// One request by id, e.g. an old one a push or notification points to; null when gone.
  Future<HrRequest?> fetchRequest(String id);

  Future<HrRequest> saveRequest(HrRequest request);

  Future<void> reviewRequest(String id, RequestStatus decision);

  /// Deletes one of my pending (draft) requests.
  Future<void> deleteRequest(String id);

  /// The content of a file attached on the server.
  Future<Uint8List> downloadAttachment(String url);

  void clearSession();
}

class SampleRequestService implements RequestService {
  final SampleData data;

  SampleRequestService(this.data);

  @override
  Future<Uint8List> downloadAttachment(String url) =>
      throw UnsupportedError('Sample requests have no files on a server');

  @override
  void clearSession() {}

  @override
  Future<List<HrRequest>> fetchMyRequests({RequestCategory? category}) async {
    await Future.delayed(SampleData.fakeDelay);
    return data.requests
        .where((r) => r.employeeId == data.me.id && (category == null || r.category == category))
        .toList();
  }

  @override
  Future<List<HrRequest>> fetchTeamRequests({RequestCategory? category}) async {
    await Future.delayed(SampleData.fakeDelay);
    return data.requests
        .where((r) =>
            r.employeeId != data.me.id &&
            r.approverId == data.myUserId &&
            (category == null || r.category == category))
        .toList();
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

  @override
  Future<List<HrRequest>> fetchMyRequestsBetween(DateTime from, DateTime to) async {
    await Future.delayed(SampleData.fakeDelay);
    return data.requests
        .where((r) =>
            r.employeeId == data.me.id &&
            r.category != RequestCategory.compOff &&
            r.status != RequestStatus.rejected &&
            !r.fromDate.isAfter(to) &&
            !(r.toDate ?? r.fromDate).isBefore(from))
        .toList();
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
  Future<HrRequest?> fetchRequest(String id) async {
    await Future.delayed(SampleData.fakeDelay);
    return data.requests.where((r) => r.id == id).firstOrNull;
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

  @override
  Future<void> deleteRequest(String id) async {
    await Future.delayed(SampleData.fakeDelay);
    final before = data.requests.length;
    data.requests.removeWhere((r) => r.id == id);
    if (data.requests.length == before) throw StateError('Request $id not found');
    await data.save();
  }
}
