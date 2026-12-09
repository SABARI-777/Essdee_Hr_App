import 'package:dio/dio.dart' show MultipartFile;
import 'package:flutter/foundation.dart';

import '../../models/hr_request.dart';
import '../../models/request_history_query.dart';
import '../core/api_client.dart';
import '../core/frappe_session.dart';
import '../core/frappe_values.dart';
import 'request_doctypes.dart';
import 'request_service.dart';

class FrappeRequestService implements RequestService {
  final FrappeSession session;

  FrappeRequestService(this.session);

  ApiClient get _api => session.api;

  final Map<String, RequestDoctype> _doctypeById = {};
  // Insert worked but an upload failed -> a retry must update that document, not insert again.
  final Map<String, String> _savedIdByLocalId = {}; // local id -> Frappe name
  final Map<String, Map<String, String>> _uploadedFiles = {}; // Frappe name -> file key -> file URL

  @override
  void clearSession() {
    session.clear();
    _doctypeById.clear();
    _savedIdByLocalId.clear();
    _uploadedFiles.clear();
  }

  List<HrRequest> _parse(RequestDoctype type, List<dynamic> rows) {
    final requests = <HrRequest>[];
    for (final row in rows.cast<Map<String, dynamic>>()) {
      final request = type.fromFrappe(row, session.approverName);
      if (request == null) continue;
      _doctypeById[request.id] = type;
      requests.add(request);
    }
    return requests;
  }

  /// Finished requests loaded per DocType for overview lists; full history is paged.
  static const _overviewHistoryLimit = 20;

  @override
  Future<List<HrRequest>> fetchMyRequests({RequestCategory? category}) async {
    final me = await session.me();
    await session.ensureApprovers();
    final types = _typesFor(category);
    final lists = await Future.wait([
      for (final type in types) ...[
        _api.getList(type.doctype,
            fields: type.fields,
            filters: [['employee', '=', me.employeeId], ['status', 'in', ['Open', 'Draft']]],
            orderBy: '${type.fromDateField} desc'),
        _historyRows(me, type, RequestHistoryQuery(source: RequestHistorySource.mine, category: type.category),
            start: 0, limit: _overviewHistoryLimit),
      ],
    ]);
    // Two lists per DocType: pending, then finished.
    return _withAttachments([for (var i = 0; i < lists.length; i++) ..._parse(types[i ~/ 2], lists[i])]);
  }

  @override
  Future<List<HrRequest>> fetchMyRequestsBetween(DateTime from, DateTime to) async {
    final me = await session.me();
    final (first, last) = (frappeDate(from), frappeDate(to));
    // Each DocType's own date fields; a range overlaps when it starts by [to] and ends from [from].
    final days = {
      RequestDoctype.leave: [['from_date', '<=', last], ['to_date', '>=', first]],
      RequestDoctype.permission: [['start_date', '<=', last], ['end_date', '>=', first]],
      RequestDoctype.missPunch: [['date_of_miss_punch', 'between', [first, last]]],
    };
    final lists = await Future.wait([
      for (final MapEntry(key: type, value: filters) in days.entries)
        _api.getList(type.doctype,
            fields: type.fields,
            filters: [['employee', '=', me.employeeId], ['status', 'in', ['Open', 'Approved']], ...filters],
            limit: 0),
    ]);
    final types = days.keys.toList();
    return [for (var i = 0; i < lists.length; i++) ..._parse(types[i], lists[i])];
  }

  /// Adds the files attached to each request on the server, in one call.
  Future<List<HrRequest>> _withAttachments(List<HrRequest> requests) async {
    if (requests.isEmpty) return requests;
    final rows = await _api.getList('File',
        fields: ['file_name', 'file_url', 'file_size', 'attached_to_doctype', 'attached_to_name'],
        filters: [
          ['attached_to_doctype', 'in', {for (final r in requests) _doctypeById[r.id]!.doctype}.toList()],
          ['attached_to_name', 'in', [for (final r in requests) r.id]],
        ],
        orderBy: 'creation asc',
        limit: 0);
    final byRequest = <String, List<Attachment>>{};
    for (final row in rows) {
      final key = '${row['attached_to_doctype']}/${row['attached_to_name']}';
      byRequest.putIfAbsent(key, () => []).add(Attachment(
            name: row['file_name'] as String,
            sizeBytes: (row['file_size'] as num?)?.toInt() ?? 0,
            url: row['file_url'] as String,
          ));
    }
    return [
      for (final r in requests)
        r.copyWith(attachments: byRequest['${_doctypeById[r.id]!.doctype}/${r.id}'] ?? const []),
    ];
  }

  static List<RequestDoctype> _typesFor(RequestCategory? category) =>
      category == null ? RequestDoctype.all : [RequestDoctype.of(category)];

  @override
  Future<PageResult<HrRequest>> fetchRequestHistory(
    RequestHistoryQuery query, {
    required int start,
    required int limit,
  }) async {
    final me = await session.me();
    await session.ensureApprovers();
    final type = RequestDoctype.of(query.category);
    final rows = await _historyRows(me, type, query, start: start, limit: limit);
    return PageResult(
      items: await _withAttachments(_parse(type, rows)),
      nextStart: start + rows.length,
      hasMore: rows.length == limit,
    );
  }

  Future<List<dynamic>> _historyRows(
    FrappeUser me,
    RequestDoctype type,
    RequestHistoryQuery query, {
    required int start,
    required int limit,
  }) async {
    try {
      return await _api.getList(type.doctype,
          fields: type.fields,
          filters: _historyFilters(me, type, query),
          // name breaks ties, so rows never move between pages.
          orderBy: '${type.fromDateField} desc, name desc',
          start: start,
          limit: limit);
    } on ApiException catch (e) {
      // The Employee role may not have read access to others' documents.
      if (query.source != RequestHistorySource.reviewed || e.statusCode != 403) rethrow;
      debugPrint('No permission to list reviewed ${type.doctype}: $e');
      return const [];
    }
  }

  static List<List<Object?>> _historyFilters(FrappeUser me, RequestDoctype type, RequestHistoryQuery q) => [
        if (q.source == RequestHistorySource.mine)
          ['employee', '=', me.employeeId]
        else ...[
          [type.approverField, '=', me.userId],
          ['employee', '!=', me.employeeId],
        ],
        ['status', 'in', [if (q.status == null) ...['Approved', 'Rejected'] else q.status!.label]],
        if (q.employeeName != null) ['employee_name', '=', q.employeeName],
        if (q.from != null) [type.fromDateField, '>=', frappeDate(q.from!)],
        if (q.to != null) [type.fromDateField, '<=', frappeDate(q.to!)],
      ];

  @override
  Future<List<HrRequest>> fetchTeamRequests({RequestCategory? category}) async {
    final me = await session.me();
    final types = _typesFor(category);
    final results = await Future.wait([for (final type in types) _pendingApprovals(me, type.category)]);
    final pending = <HrRequest>[];
    for (var i = 0; i < results.length; i++) {
      final type = types[i];
      // Some methods don't return the approver column: it is me by definition.
      final rows = [for (final r in (results[i] as List).cast<Map<String, dynamic>>())
          {type.approverField: me.userId, ...r}];
      pending.addAll(_parse(type, rows));
    }
    final reviewed = await Future.wait([
      for (final type in types)
        _historyRows(me, type, RequestHistoryQuery(source: RequestHistorySource.reviewed, category: type.category),
                start: 0, limit: _overviewHistoryLimit)
            .then((rows) => _parse(type, rows)),
    ]);
    return _withAttachments([...pending, for (final list in reviewed) ...list]);
  }

  Future<dynamic> _pendingApprovals(FrappeUser me, RequestCategory category) => switch (category) {
        RequestCategory.leave => _api.get('hrms.api.get_leave_applications',
            {'employee': me.employeeId, 'approver_id': me.userId, 'for_approval': 1}),
        RequestCategory.permission => _api.get('essdee_attendance.api.get_permission_applications',
            {'employee': me.employeeId, 'approver_id': me.userId, 'for_approval': 1}),
        RequestCategory.missPunch =>
          _api.get('essdee_attendance.api.get_miss_punch_requests', {'employee': me.employeeId, 'is_all': 1}),
        RequestCategory.compOff => _api.get('essdee_attendance.api.get_compensation_requests',
            {'employee': me.employeeId, 'get_my_teams': 1}),
      };

  /// The DocType is known once the request was listed; otherwise each one is tried.
  @override
  Future<HrRequest?> fetchRequest(String id) async {
    await session.ensureApprovers();
    final known = _doctypeById[id];
    for (final type in known == null ? RequestDoctype.all : [known]) {
      try {
        final parsed = _parse(type, [await _api.getDoc(type.doctype, id)]);
        if (parsed.isNotEmpty) return (await _withAttachments(parsed)).single;
      } on ApiException catch (e) {
        if (e.kind != ApiErrorKind.notFound && e.kind != ApiErrorKind.permission) rethrow;
      }
    }
    return null;
  }

  @override
  Future<HrRequest> saveRequest(HrRequest request) async {
    final me = await session.me();
    await session.ensureApprovers();
    final id = _savedIdByLocalId[request.id] ?? request.id;
    final existing = _doctypeById[id];
    final type = existing ?? RequestDoctype.of(request.category);
    final values = type.toFrappe(request, employeeId: me.employeeId, approverId: session.approverId(request.approver));
    final saved = existing == null ? await _api.insert(type.doctype, values) : await _api.update(type.doctype, id, values);
    final name = saved['name'] as String;
    _savedIdByLocalId[request.id] = name;
    _doctypeById[name] = type;
    final attachments = await _uploadNewFiles(type, name, request.attachments);
    return _parse(type, [saved]).single.copyWith(attachments: attachments);
  }

  /// Uploads files not yet on the server; returns all of them with their server URLs.
  Future<List<Attachment>> _uploadNewFiles(RequestDoctype type, String name, List<Attachment> attachments) async {
    final uploaded = _uploadedFiles.putIfAbsent(name, () => {});
    final result = <Attachment>[];
    for (final file in attachments) {
      final key = '${file.name}:${file.sizeBytes}';
      final url = file.url ?? uploaded[key] ?? await _upload(type, name, file);
      uploaded[key] = url;
      result.add(Attachment(name: file.name, sizeBytes: file.sizeBytes, url: url));
    }
    return result;
  }

  Future<String> _upload(RequestDoctype type, String name, Attachment file) async {
    final path = file.path;
    final bytes = file.bytes;
    final MultipartFile part;
    if (path != null) {
      part = await MultipartFile.fromFile(path, filename: file.name);
    } else if (bytes != null) {
      part = MultipartFile.fromBytes(bytes, filename: file.name);
    } else {
      throw ApiException(
          'The request was saved, but "${file.name}" can no longer be read. Remove it and attach it again.');
    }
    try {
      return await _api.uploadFile(doctype: type.doctype, docname: name, file: part);
    } on ApiException catch (e) {
      throw ApiException(
        'The request was saved, but "${file.name}" could not be uploaded. Tap Save to try the upload again.',
        statusCode: e.statusCode,
        kind: e.kind,
      );
    }
  }

  @override
  Future<Uint8List> downloadAttachment(String url) => _api.download(url);

  @override
  Future<void> reviewRequest(String id, RequestStatus decision) async {
    final type = _doctypeById[id];
    if (type == null) throw StateError('Request $id not found');
    final status = decision == RequestStatus.approved ? 'Approved' : 'Rejected';
    if (type.approvedByMethod) {
      await _api.post('essdee_attendance.api.approve_reject_permDoc',
          {'doctype': type.doctype, 'docname': id, 'status': status});
    } else {
      await _api.update(type.doctype, id, {'status': status, 'docstatus': 1});
    }
  }

  @override
  Future<void> deleteRequest(String id) async {
    final type = _doctypeById[id];
    if (type == null) throw StateError('Request $id not found');
    await _api.delete(type.doctype, id);
    _doctypeById.remove(id);
    _uploadedFiles.remove(id);
    _savedIdByLocalId.removeWhere((_, name) => name == id);
  }
}
