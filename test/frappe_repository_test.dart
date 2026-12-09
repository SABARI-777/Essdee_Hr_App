import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:essdee_hr/models/attendance_log.dart';
import 'package:essdee_hr/models/employee.dart';
import 'package:essdee_hr/models/evaluation.dart';
import 'package:essdee_hr/models/hr_notification.dart';
import 'package:essdee_hr/models/hr_request.dart';
import 'package:essdee_hr/models/request_conflicts.dart';
import 'package:essdee_hr/screens/evaluation/evaluation_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;
import 'package:essdee_hr/services/services.dart';
import 'package:essdee_hr/providers/employee/employee_providers.dart';
import 'package:essdee_hr/providers/evaluation/evaluation_providers.dart';

/// Fake server: answers by "METHOD path" and records every request.
class FakeFrappe implements HttpClientAdapter {
  final Map<String, Object? Function(RequestOptions)> routes;
  final List<RequestOptions> calls = [];

  FakeFrappe(this.routes);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    calls.add(options);
    final key = '${options.method} ${Uri.decodeComponent(options.path)}';
    final handler = routes[key];
    if (handler == null) {
      return ResponseBody.fromString(
          jsonEncode({'exception': 'frappe.exceptions.DoesNotExistError: No route $key'}), 404,
          headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
    }
    final result = handler(options);
    final (status, json) = result is (int, Object?) ? result : (200, result);
    return ResponseBody.fromString(jsonEncode(json), status,
        headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
  }

  @override
  void close({bool force = false}) {}
}

/// Plays back [outcomes] in order: an HTTP status or a DioExceptionType.
class _ScriptedAdapter implements HttpClientAdapter {
  final List<Object> outcomes;
  final List<RequestOptions> calls;

  _ScriptedAdapter(this.outcomes, this.calls);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    final outcome = outcomes[calls.length];
    calls.add(options);
    if (outcome is DioExceptionType) throw DioException(requestOptions: options, type: outcome);
    final status = outcome as int;
    final json = status == 200
        ? {'message': 'ok', 'data': {}}
        : status >= 500
            ? {'exception': 'Traceback ... KeyError: employee'}
            : {};
    return ResponseBody.fromString(jsonEncode(json), status,
        headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> message(Object? value) => {'message': value};

/// Applies the request's status filter to [rows], like Frappe does.
Object? Function(RequestOptions) statusFiltered(List<Map<String, Object?>> rows) => (options) {
      final filters = jsonDecode(options.queryParameters['filters'] as String) as List;
      final statuses = [
        for (final f in filters)
          if (f[0] == 'status' && f[1] == 'in') ...(f[2] as List)
      ];
      return data([for (final r in rows) if (statuses.isEmpty || statuses.contains(r['status'])) r]);
    };
Map<String, dynamic> data(Object? value) => {'data': value};

Map<String, Object? Function(RequestOptions)> baseRoutes() => {
      'GET /api/resource/File': (_) => data(const []),
      'GET /api/method/hrms.api.get_current_employee_info': (_) => message({
            'name': 'HR-EMP-1',
            'employee_name': 'JOHN',
            'user_id': 'john@essdee.fit',
          }),
      'GET /api/method/essdee_attendance.api.get_permission_approval_details': (_) => message({
            'approver': 'michael@essdee.fit',
            'department_approvers': [
              {'name': 'michael@essdee.fit', 'full_name': 'MICHAEL BROWN'},
            ],
          }),
    };

(AppServices, FakeFrappe) repositoryWith(Map<String, Object? Function(RequestOptions)> routes,
    {HrStorage? storage}) {
  final fake = FakeFrappe({...baseRoutes(), ...routes});
  final dio = Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = fake;
  return (AppServices.frappe(ApiClient(dio), storage: storage), fake);
}

void main() {
  test('a failed "who am I" is not kept: the next screen asks again', () async {
    var isDown = true;
    final (repo, fake) = repositoryWith({
      'GET /api/method/hrms.api.get_current_employee_info': (_) => isDown
          ? (500, {'exception': 'down'})
          : message({'name': 'HR-EMP-1', 'employee_name': 'JOHN', 'user_id': 'john@essdee.fit'}),
    });
    await expectLater(repo.employee.fetchApprovers(), throwsA(isA<ApiException>()));
    isDown = false;
    expect(await repo.employee.fetchApprovers(), ['MICHAEL BROWN']);
    expect(fake.calls.where((c) => c.path.endsWith('get_current_employee_info')).length, 2);
  });

  test('refreshing the approvers after they loaded asks the server again', () async {
    final (repo, fake) = repositoryWith({});
    await repo.employee.fetchApprovers();
    await repo.employee.fetchApprovers(); // pull to refresh
    expect(fake.calls.where((c) => c.path.endsWith('get_permission_approval_details')).length, 2);
  });

  test('screens loading at once ask the server who I am and my approvers only once', () async {
    final (repo, fake) = repositoryWith({
      'GET /api/resource/Employee/HR-EMP-1': (_) => data({'name': 'HR-EMP-1'}),
      'GET /api/resource/Employee Checkin': (_) => data(const []),
      'GET /api/resource/Employee': (_) => data(const []),
      for (final doctype in ['Leave Application', 'Essdee Permission Application', 'Essdee Punch Request',
        'Essdee Compensatory Request', 'File'])
        'GET /api/resource/$doctype': (_) => data(const []),
    });
    await Future.wait([
      for (final category in RequestCategory.values) repo.requests.fetchMyRequests(category: category),
      repo.employee.fetchCurrentEmployee(),
    ]);
    int calls(String method) => fake.calls.where((c) => c.path.endsWith(method)).length;
    expect(calls('get_current_employee_info'), 1);
    expect(calls('get_permission_approval_details'), lessThanOrEqualTo(1));
  });

  group('value formats', () {
    test('Frappe times become HH:mm', () {
      expect(hhmm('9:05:00'), '09:05');
      expect(hhmm('2026-11-02 18:10:00'), '18:10');
      expect(hhmm(null), isNull);
      expect(frappeDate(DateTime(2026, 1, 5)), '2026-01-05');
    });
  });

  group('requests', () {
    test('my requests: 4 DocTypes mapped, cancelled drafts hidden, rejected kept', () async {
      final (repo, _) = repositoryWith({
        'GET /api/resource/Leave Application': statusFiltered([
              {'name': 'HR-LAP-1', 'employee_name': 'JOHN', 'leave_type': 'Casual Leave',
                'status': 'Open', 'docstatus': 0, 'from_date': '2026-10-22', 'to_date': '2026-10-23',
                'half_day': 0, 'description': 'Family', 'leave_approver': 'michael@essdee.fit'},
              {'name': 'HR-LAP-2', 'employee_name': 'JOHN', 'status': 'Open', 'docstatus': 2,
                'from_date': '2026-10-01'},
            ]),
        'GET /api/resource/Essdee Permission Application': statusFiltered([
              {'name': 'PER-1', 'employee_name': 'JOHN', 'permission_type': 'On Duty',
                'status': 'Rejected', 'docstatus': 2, 'start_date': '2026-10-20',
                'start_time': '10:00:00', 'end_time': '11:00:00', 'purpose': 'Bank'},
            ]),
        'GET /api/resource/Essdee Punch Request': statusFiltered([
              {'name': 'EPR-1', 'employee_name': 'JOHN', 'status': 'Approved', 'docstatus': 1,
                'date_of_miss_punch': '2026-10-24', 'punch_time': '18:05:00',
                'missed_time': 'Out Time', 'punch_approver': 'michael@essdee.fit'},
            ]),
        'GET /api/resource/Essdee Compensatory Request': (_) => data(const []),
      });

      final requests = await repo.requests.fetchMyRequests();

      expect(requests.map((r) => r.id), ['HR-LAP-1', 'PER-1', 'EPR-1']);
      final leave = requests[0];
      expect(leave.category, RequestCategory.leave);
      expect(leave.status, RequestStatus.pending);
      expect(leave.approver, 'MICHAEL BROWN');
      expect(leave.toDate, DateTime(2026, 10, 23));
      expect(requests[1].status, RequestStatus.rejected);
      expect(requests[1].startTime, '10:00');
      expect(requests[2].missedPunch, 'Check Out');
      expect(requests[2].approvedBy, 'MICHAEL BROWN');
    });

    test('new request is inserted with Frappe field names', () async {
      Map<String, dynamic>? sent;
      final (repo, _) = repositoryWith({
        'POST /api/resource/Essdee Punch Request': (options) {
          sent = options.data as Map<String, dynamic>;
          return data({...sent!, 'name': 'EPR-9', 'employee_name': 'JOHN', 'status': 'Open',
            'docstatus': 0});
        },
      });

      final saved = await repo.requests.saveRequest(HrRequest(
        id: 'N123',
        category: RequestCategory.missPunch,
        employee: 'JOHN',
        employeeId: 'HR-EMP-00001',
        fromDate: DateTime(2026, 11, 3),
        punchTime: '09:30',
        missedPunch: 'Check In',
        reason: 'Forgot',
        approver: 'MICHAEL BROWN',
      ));

      expect(sent, {
        'employee': 'HR-EMP-1',
        'punch_approver': 'michael@essdee.fit',
        'date_of_miss_punch': '2026-11-03',
        'punch_time': '09:30:00',
        'missed_time': 'In Time',
        'reason': 'Forgot',
      });
      expect(saved.id, 'EPR-9');
    });

    // Field names checked against the DocType JSON in hrms and essdee_attendance.
    for (final (category, doctype, request, expected) in [
      (
        RequestCategory.leave,
        'Leave Application',
        HrRequest(id: 'N1', category: RequestCategory.leave, employee: 'JOHN', employeeId: 'E', type: 'Sick Leave',
            fromDate: DateTime(2026, 11, 3), toDate: DateTime(2026, 11, 4), halfDay: true,
            halfDayDate: DateTime(2026, 11, 4), reason: 'Fever', approver: 'MICHAEL BROWN'),
        {'employee': 'HR-EMP-1', 'leave_approver': 'michael@essdee.fit', 'leave_type': 'Sick Leave',
          'from_date': '2026-11-03', 'to_date': '2026-11-04', 'half_day': 1, 'half_day_date': '2026-11-04',
          'description': 'Fever'},
      ),
      (
        RequestCategory.permission,
        'Essdee Permission Application',
        HrRequest(id: 'N2', category: RequestCategory.permission, employee: 'JOHN', employeeId: 'E',
            type: 'On Duty', fromDate: DateTime(2026, 11, 3), startTime: '10:00', endTime: '11:30',
            reason: 'Bank visit', approver: 'MICHAEL BROWN'),
        {'employee': 'HR-EMP-1', 'permission_approver': 'michael@essdee.fit', 'permission_type': 'On Duty',
          'start_date': '2026-11-03', 'end_date': '2026-11-03', 'start_time': '10:00:00',
          'end_time': '11:30:00', 'purpose': 'Bank visit'},
      ),
      (
        RequestCategory.compOff,
        'Essdee Compensatory Request',
        HrRequest(id: 'N3', category: RequestCategory.compOff, employee: 'JOHN', employeeId: 'E',
            fromDate: DateTime(2026, 11, 10), workedDate: DateTime(2026, 11, 8), startTime: '22:00',
            endTime: '06:00', reason: 'Night shift', approver: 'MICHAEL BROWN'),
        {'employee': 'HR-EMP-1', 'compensatory_approver': 'michael@essdee.fit', 'worked_date': '2026-11-08',
          'compensation_date': '2026-11-10', 'start_time': '22:00:00', 'end_time': '06:00:00',
          'reason': 'Night shift'},
      ),
    ]) {
      test('a new ${category.label} request is sent with its DocType\'s field names', () async {
        Map<String, dynamic>? sent;
        final (repo, _) = repositoryWith({
          'POST /api/resource/$doctype': (options) {
            sent = Map.of(options.data as Map<String, dynamic>);
            return data({...sent!, 'name': 'DOC-1', 'status': 'Open', 'docstatus': 0});
          },
        });

        await repo.requests.saveRequest(request);

        sent!.remove('posting_date'); // today's date
        expect(sent, expected);
      });
    }

    test('delete removes the request\'s own DocType document', () async {
      final (repo, fake) = repositoryWith({
        'POST /api/resource/Essdee Compensatory Request': (options) =>
            data({...options.data as Map<String, dynamic>, 'name': 'ECR-7', 'status': 'Open', 'docstatus': 0}),
        'DELETE /api/resource/Essdee Compensatory Request/ECR-7': (_) => message('ok'),
      });
      final saved = await repo.requests.saveRequest(HrRequest(id: 'N4', category: RequestCategory.compOff,
          employee: 'JOHN', employeeId: 'E', fromDate: DateTime(2026, 11, 10), workedDate: DateTime(2026, 11, 8),
          startTime: '09:00', endTime: '18:00', reason: 'Sunday', approver: 'MICHAEL BROWN'));

      await repo.requests.deleteRequest(saved.id);

      expect(fake.calls.last.method, 'DELETE');
      expect(Uri.decodeComponent(fake.calls.last.path), '/api/resource/Essdee Compensatory Request/ECR-7');
      await expectLater(repo.requests.deleteRequest(saved.id), throwsStateError); // gone from the app too
    });

    test('upload failure: the retry updates the saved request and uploads only the missing file', () async {
      final dir = Directory.systemTemp.createTempSync('essdee_upload');
      addTearDown(() => dir.deleteSync(recursive: true));
      Attachment file(String name) {
        final f = File('${dir.path}/$name')..writeAsStringSync(name);
        return Attachment(name: name, sizeBytes: f.lengthSync(), path: f.path);
      }

      var failUpload = true;
      final uploaded = <String>[];
      Object? savedRow(RequestOptions options) => data({...options.data as Map<String, dynamic>,
        'name': 'EPR-9', 'employee_name': 'JOHN', 'status': 'Open', 'docstatus': 0});
      final (repo, fake) = repositoryWith({
        'POST /api/resource/Essdee Punch Request': savedRow,
        'PUT /api/resource/Essdee Punch Request/EPR-9': savedRow,
        'POST /api/method/upload_file': (options) {
          final name = (options.data as FormData).files.single.value.filename!;
          if (name == 'b.pdf' && failUpload) {
            return (417, {'exception': 'frappe.exceptions.ValidationError: File too large'});
          }
          uploaded.add(name);
          return message({'file_url': '/private/files/$name'});
        },
      });
      final request = HrRequest(
        id: 'N123',
        category: RequestCategory.missPunch,
        employee: 'JOHN',
        employeeId: 'HR-EMP-00001',
        fromDate: DateTime(2026, 11, 3),
        punchTime: '09:30',
        approver: 'MICHAEL BROWN',
        attachments: [file('a.pdf'), file('b.pdf')],
      );

      await expectLater(repo.requests.saveRequest(request),
          throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('was saved'))));
      failUpload = false;
      final saved = await repo.requests.saveRequest(request); // same local id, as the form retries

      final writes = fake.calls.where((c) => c.method != 'GET').map((c) => '${c.method} ${c.path}');
      expect(writes.where((w) => w.startsWith('POST /api/resource')), hasLength(1));
      expect(writes, contains('PUT /api/resource/Essdee Punch Request/EPR-9'));
      expect(uploaded, ['a.pdf', 'b.pdf']); // a.pdf only once
      expect(saved.id, 'EPR-9');
    });

    test('web: a picked file without a path is uploaded from its bytes', () async {
      final uploaded = <String>[];
      final (repo, _) = repositoryWith({
        'POST /api/resource/Essdee Punch Request': (options) => data({...options.data as Map<String, dynamic>,
              'name': 'EPR-9', 'employee_name': 'JOHN', 'status': 'Open', 'docstatus': 0}),
        'POST /api/method/upload_file': (options) {
          final form = options.data as FormData;
          final docname = form.fields.firstWhere((f) => f.key == 'docname').value;
          uploaded.add('$docname/${form.files.single.value.filename}');
          return message({'file_url': '/private/files/leave.pdf'});
        },
      });

      final saved = await repo.requests.saveRequest(HrRequest(
        id: 'N1',
        category: RequestCategory.missPunch,
        employee: 'JOHN',
        employeeId: 'HR-EMP-1',
        fromDate: DateTime(2026, 11, 3),
        punchTime: '09:30',
        approver: 'MICHAEL BROWN',
        attachments: [Attachment(name: 'leave.pdf', sizeBytes: 3, bytes: Uint8List.fromList([1, 2, 3]))],
      ));

      expect(uploaded, ['EPR-9/leave.pdf']);
      expect(saved.attachments.single.url, '/private/files/leave.pdf');
    });

    test('a file that can no longer be read fails loudly instead of being skipped', () async {
      final (repo, fake) = repositoryWith({
        'POST /api/resource/Essdee Punch Request': (options) => data({...options.data as Map<String, dynamic>,
              'name': 'EPR-9', 'employee_name': 'JOHN', 'status': 'Open', 'docstatus': 0}),
      });

      await expectLater(
          repo.requests.saveRequest(HrRequest(
            id: 'N1',
            category: RequestCategory.missPunch,
            employee: 'JOHN',
            employeeId: 'HR-EMP-1',
            fromDate: DateTime(2026, 11, 3),
            punchTime: '09:30',
            approver: 'MICHAEL BROWN',
            attachments: const [Attachment(name: 'gone.pdf', sizeBytes: 3)],
          )),
          throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('attach it again'))));
      expect(fake.calls.where((c) => c.path.contains('upload_file')), isEmpty);
    });

    test('loaded requests show the files attached on the server', () async {
      List<dynamic>? fileFilters;
      final (repo, _) = repositoryWith({
        'GET /api/resource/Leave Application': statusFiltered([
              {'name': 'HR-LAP-1', 'employee_name': 'JOHN', 'leave_type': 'Casual Leave',
                'status': 'Open', 'docstatus': 0, 'from_date': '2026-10-22', 'to_date': '2026-10-22'},
              {'name': 'HR-LAP-2', 'employee_name': 'JOHN', 'leave_type': 'Casual Leave',
                'status': 'Open', 'docstatus': 0, 'from_date': '2026-10-20', 'to_date': '2026-10-20'},
            ]),
        'GET /api/resource/File': (options) {
          fileFilters = jsonDecode(options.queryParameters['filters'] as String) as List;
          return data([
            {'file_name': 'medical.pdf', 'file_url': '/private/files/medical.pdf', 'file_size': 2048,
              'attached_to_doctype': 'Leave Application', 'attached_to_name': 'HR-LAP-1'},
          ]);
        },
      });

      final requests = await repo.requests.fetchMyRequests(category: RequestCategory.leave);

      expect(fileFilters, [
        ['attached_to_doctype', 'in', ['Leave Application']],
        ['attached_to_name', 'in', ['HR-LAP-1', 'HR-LAP-2']],
      ]);
      final first = requests.firstWhere((r) => r.id == 'HR-LAP-1');
      expect(first.attachments.single.name, 'medical.pdf');
      expect(first.attachments.single.isUploaded, isTrue);
      expect(requests.firstWhere((r) => r.id == 'HR-LAP-2').attachments, isEmpty);
    });

    test('an attached file is downloaded with the login, to open it', () async {
      final (repo, fake) = repositoryWith({
        'GET /private/files/medical.pdf': (_) => 'PDF',
      });

      final bytes = await repo.requests.downloadAttachment('/private/files/medical.pdf');

      expect(utf8.decode(bytes), '"PDF"');
      expect(fake.calls.single.path, '/private/files/medical.pdf');
    });

    test('a row with a missing date or bad value is skipped, the rest still shows', () async {
      final (repo, _) = repositoryWith({
        'GET /api/resource/Leave Application': statusFiltered([
              {'name': 'HR-LAP-1', 'employee': 'HR-EMP-1', 'status': 'Open', 'docstatus': 0},
              {'name': 'HR-LAP-2', 'employee': 'HR-EMP-1', 'status': 'Open', 'docstatus': 0,
                'from_date': '2026-10-22', 'start_time': 905},
            ]),
        'GET /api/resource/Essdee Permission Application': statusFiltered(const []),
        'GET /api/resource/Essdee Punch Request': statusFiltered(const []),
        'GET /api/resource/Essdee Compensatory Request': statusFiltered(const []),
      });
      final requests = await repo.requests.fetchMyRequests();
      expect(requests.map((r) => r.id), ['HR-LAP-2']);
      expect(requests.single.employeeId, 'HR-EMP-1');
    });

    test('a login without an Employee gives a readable error, not a crash', () async {
      final (repo, _) = repositoryWith({
        'GET /api/method/hrms.api.get_current_employee_info': (_) => message({'name': 'HR-EMP-1'}),
      });
      await expectLater(repo.requests.fetchMyRequests(),
          throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('No active Employee'))));
    });

    test("approvers: the employee's default approver comes first", () async {
      final (repo, _) = repositoryWith({
        'GET /api/method/essdee_attendance.api.get_permission_approval_details': (_) => message({
              'approver': 'emma@essdee.fit',
              'department_approvers': [
                {'name': 'michael@essdee.fit', 'full_name': 'MICHAEL BROWN'},
                {'name': 'emma@essdee.fit', 'full_name': 'EMMA'},
              ],
            }),
      });
      expect(await repo.employee.fetchApprovers(), ['EMMA', 'MICHAEL BROWN']);
    });

    // My approved leave HR-LAP-5 is the one notification; [inbox] are its FCM Notification rows.
    Map<String, Object? Function(RequestOptions)> inboxRoutes(List<Map<String, Object?>> inbox,
            List<String> markedRead) =>
        {
          'GET /api/resource/Leave Application': (options) =>
              options.queryParameters['filters'].toString().contains('leave_approver')
                  ? data(const [])
                  : statusFiltered([
                      {'name': 'HR-LAP-5', 'employee': 'HR-EMP-1', 'employee_name': 'JOHN', 'status': 'Approved',
                        'docstatus': 1, 'from_date': '2026-11-02', 'to_date': '2026-11-02',
                        'leave_approver': 'michael@essdee.fit'},
                    ])(options),
          for (final doctype in ['Essdee Permission Application', 'Essdee Punch Request', 'Essdee Compensatory Request'])
            'GET /api/resource/$doctype': (_) => data(const []),
          for (final method in [
            'hrms.api.get_leave_applications',
            'essdee_attendance.api.get_permission_applications',
            'essdee_attendance.api.get_miss_punch_requests',
            'essdee_attendance.api.get_compensation_requests',
            'essdee_attendance.api.get_evaluation_forms',
          ])
            'GET /api/method/$method': (_) => message(const []),
          'GET /api/method/frappe_fcm.api.get_notifications': (_) => message(inbox),
          'POST /api/method/frappe_fcm.api.mark_read': (options) {
            final name = (options.data as Map)['name'] as String;
            markedRead.add(name);
            for (final row in inbox) {
              if (row['name'] == name) row['read'] = 1;
            }
            return message(null);
          },
        };

    test('read state is the FCM Notification Read checkbox, the same on every device', () async {
      final (unread, _) = repositoryWith(inboxRoutes([
        {'name': 'FCM-1', 'reference_name': 'HR-LAP-5', 'read': 0},
      ], []));
      final (readElsewhere, _) = repositoryWith(inboxRoutes([
        {'name': 'FCM-1', 'reference_name': 'HR-LAP-5', 'read': 1},
      ], []));

      expect((await unread.notifications.fetchNotifications()).map((n) => (n.id, n.read)), [('update:HR-LAP-5', false)]);
      expect((await readElsewhere.notifications.fetchNotifications()).single.read, isTrue);
    });

    test('reading a notification ticks Read on its FCM Notification rows', () async {
      final marked = <String>[];
      final (repo, _) = repositoryWith(inboxRoutes([
        {'name': 'FCM-1', 'reference_name': 'HR-LAP-5', 'read': 0},
        {'name': 'FCM-2', 'reference_name': 'HR-LAP-5', 'read': 1},
      ], marked));

      await repo.notifications.markNotificationRead('update:HR-LAP-5');

      expect(marked, ['FCM-1']);
      expect((await repo.notifications.fetchNotifications()).single.read, isTrue);
    });

    test('given the loaded lists, notifications fetch only the inbox', () async {
      final (repo, fake) = repositoryWith(inboxRoutes([
        {'name': 'FCM-1', 'reference_name': 'HR-LAP-5', 'read': 0},
      ], []));
      final mine = await repo.requests.fetchMyRequests();
      fake.calls.clear();

      final list = await repo.notifications.fetchNotifications(
          loaded: (requests: mine, evaluation: const Evaluation(formId: '')));

      expect(list.map((n) => (n.id, n.read)), [('update:HR-LAP-5', false)]);
      expect(fake.calls.map((c) => c.uri.path), ['/api/method/frappe_fcm.api.get_notifications']);
    });

    test('the evaluation notification keeps its place across refreshes', () async {
      final (repo, _) = repositoryWith({
        ...inboxRoutes([], []),
        'GET /api/method/essdee_attendance.api.get_evaluation_forms': (_) => message([
              {'name': 'EV-1', 'status': 'Draft', 'modified': '2026-11-30 10:15:00.000000', 'questions': []},
            ]),
      });
      final first = await repo.notifications.fetchNotifications();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final again = await repo.notifications.fetchNotifications();

      DateTime evaluationTime(List<HrNotification> list) =>
          list.singleWhere((n) => n.kind == NotificationKind.evaluation).createdAt;
      expect(evaluationTime(first), DateTime(2026, 11, 30, 10, 15));
      expect(evaluationTime(again), evaluationTime(first));
      expect(first.first.id, 'evaluation:EV-1'); // newer than the 2 Nov leave, older ones would sort below
    });

    test('a request without an FCM Notification row counts as read', () async {
      final (repo, _) = repositoryWith(inboxRoutes([], []));

      expect((await repo.notifications.fetchNotifications()).single.read, isTrue);
    });

    test('approve: Leave uses approve_reject_permDoc, Comp Off sets docstatus', () async {
      final (repo, fake) = repositoryWith({
        'GET /api/method/hrms.api.get_leave_applications': (_) => message([
              {'name': 'HR-LAP-7', 'employee_name': 'EMMA', 'status': 'Open', 'docstatus': 0,
                'from_date': '2026-11-04', 'leave_approver': 'john@essdee.fit'},
            ]),
        'GET /api/method/essdee_attendance.api.get_permission_applications': (_) => message(const []),
        'GET /api/method/essdee_attendance.api.get_miss_punch_requests': (_) => message(const []),
        'GET /api/method/essdee_attendance.api.get_compensation_requests': (_) => message([
              {'name': 'ECR-3', 'employee_name': 'MAX', 'status': 'Open', 'docstatus': 0,
                'compensation_date': '2026-11-05', 'worked_date': '2026-11-01'},
            ]),
        'GET /api/resource/Leave Application': (_) => (403, {'exc_type': 'PermissionError'}),
        'GET /api/resource/Essdee Permission Application': (_) => data(const []),
        'GET /api/resource/Essdee Punch Request': (_) => data(const []),
        'GET /api/resource/Essdee Compensatory Request': (_) => data(const []),
        'POST /api/method/essdee_attendance.api.approve_reject_permDoc': (_) => message(null),
        'PUT /api/resource/Essdee Compensatory Request/ECR-3': (_) => data({'name': 'ECR-3'}),
      });

      final team = await repo.requests.fetchTeamRequests();
      expect(team.map((r) => (r.id, r.approver)), [('HR-LAP-7', 'JOHN'), ('ECR-3', 'JOHN')]);

      await repo.requests.reviewRequest('HR-LAP-7', RequestStatus.approved);
      await repo.requests.reviewRequest('ECR-3', RequestStatus.rejected);

      final approve = fake.calls.firstWhere((c) => c.path.endsWith('approve_reject_permDoc'));
      expect(approve.data, {'doctype': 'Leave Application', 'docname': 'HR-LAP-7', 'status': 'Approved'});
      final update = fake.calls.firstWhere((c) => c.method == 'PUT');
      expect(update.data, {'status': 'Rejected', 'docstatus': 1});
    });
  });

  group('team tab', () {
    Map<String, Object? Function(RequestOptions)> employeeRoutes(Object? Function(RequestOptions) team) => {
          'GET /api/resource/Employee/HR-EMP-1': (_) => data({'name': 'HR-EMP-1'}),
          'GET /api/resource/Employee Checkin': (_) => data(const []),
          'GET /api/resource/Employee': team,
        };

    test('my profile is built from Employee, my last check-in and my approver', () async {
      final (repo, _) = repositoryWith({
        'GET /api/resource/Employee/HR-EMP-1': (_) => data({
              'name': 'HR-EMP-1', 'designation': 'Tailor', 'company': 'Essdee', 'department': 'Stitching',
              'branch': 'Tiruppur', 'company_email': 'john@essdee.fit', 'cell_number': '9876543210',
              'emergency_phone_number': '9000000000', 'date_of_joining': '2025-07-13', 'image': '',
            }),
        'GET /api/resource/Employee Checkin': (_) => data([{'time': '2026-11-02 09:15:00'}]),
        'GET /api/resource/Employee': (_) => data([{'name': 'HR-EMP-2'}]), // someone reports to me
      });

      final me = await repo.employee.fetchCurrentEmployee();

      expect(me.id, 'HR-EMP-1');
      expect(me.name, 'JOHN');
      expect(me.designation, 'Tailor');
      expect(me.department, 'Stitching');
      expect(me.workLocation, 'Tiruppur');
      expect(me.email, 'john@essdee.fit');
      expect(me.phone, '9876543210');
      expect(me.emergencyContact, '9000000000');
      expect(me.dateOfJoining, DateTime(2025, 7, 13));
      expect(me.lastPunch, DateTime(2026, 11, 2, 9, 15));
      expect(me.reportingManager, 'MICHAEL BROWN');
      expect(me.hasTeam, isTrue);
      expect(me.photo, isNull); // no image set
    });

    test('the profile photo downloads once per photo, not on every refresh', () async {
      var photo = '/files/john.jpg';
      final (repo, fake) = repositoryWith({
        ...employeeRoutes((_) => data(const [])),
        'GET /api/resource/Employee/HR-EMP-1': (_) => data({'name': 'HR-EMP-1', 'image': photo}),
        'GET /files/john.jpg': (_) => 'JPG1',
        'GET /files/john-new.jpg': (_) => 'JPG2',
      });
      int downloads() => fake.calls.where((c) => c.path.startsWith('/files/')).length;

      final first = await repo.employee.fetchCurrentEmployee();
      final again = await repo.employee.fetchCurrentEmployee();
      expect(downloads(), 1);
      expect(identical(again.photo, first.photo), isTrue); // same bytes: no second decode

      photo = '/files/john-new.jpg'; // HR changed the photo
      expect(utf8.decode((await repo.employee.fetchCurrentEmployee()).photo!), '"JPG2"');
      expect(downloads(), 2);
    });

    test('no permission to read other employees means no team', () async {
      final (repo, _) = repositoryWith(employeeRoutes((_) => (403, {'exc_type': 'PermissionError'})));
      expect((await repo.employee.fetchCurrentEmployee()).hasTeam, isFalse);
    });

    test('a server error fails the load instead of hiding the Team tab', () async {
      final (repo, _) = repositoryWith(employeeRoutes((_) => (500, {'exception': 'down'})));
      await expectLater(repo.employee.fetchCurrentEmployee(), throwsA(isA<ApiException>()));
    });
  });

  group('one request by id', () {
    test('an old request not in any list is found by trying each DocType', () async {
      final (repo, fake) = repositoryWith({
        'GET /api/resource/Leave Application/HR-PER-9': (_) => (404, {'exc_type': 'DoesNotExistError'}),
        'GET /api/resource/Essdee Permission Application/HR-PER-9': (_) => data({
              'name': 'HR-PER-9', 'employee': 'HR-EMP-1', 'employee_name': 'JOHN', 'status': 'Approved',
              'docstatus': 1, 'start_date': '2025-01-05', 'start_time': '10:00:00', 'end_time': '11:00:00',
            }),
      });

      final request = await repo.requests.fetchRequest('HR-PER-9');

      expect(request?.category, RequestCategory.permission);
      expect(request?.status, RequestStatus.approved);
      expect(fake.calls.where((c) => c.path.contains('Miss Punch')), isEmpty); // stops once found
    });

    test('a request that no longer exists gives null', () async {
      final (repo, _) = repositoryWith({});
      expect(await repo.requests.fetchRequest('HR-LAP-404'), isNull);
    });
  });

  group('approvers and leave types', () {
    test('approver with my own name gets the user id added; my own user is removed', () async {
      final (repo, _) = repositoryWith({
        'GET /api/method/essdee_attendance.api.get_permission_approval_details': (_) => message({
              'approver': 'boss@essdee.fit',
              'department_approvers': [
                {'name': 'john@essdee.fit', 'full_name': 'JOHN'},
                {'name': 'boss@essdee.fit', 'full_name': 'JOHN'}, // same name as me
                {'name': 'emma@essdee.fit', 'full_name': 'EMMA'},
              ],
            }),
      });

      expect(await repo.employee.fetchApprovers(), ['JOHN (boss@essdee.fit)', 'EMMA']);
    });

    test('leave types come from hrms.api.get_leave_types', () async {
      final (repo, fake) = repositoryWith({
        'GET /api/method/hrms.api.get_leave_types': (_) => message(['Casual Leave', 'Leave Without Pay']),
      });

      expect(await repo.employee.fetchLeaveTypes(), ['Casual Leave', 'Leave Without Pay']);
      expect(fake.calls.last.queryParameters['employee'], 'HR-EMP-1');
    });
  });

  testWidgets('evaluation tab shows an empty state when no form is assigned', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        evaluationProvider.overrideWith((ref) async => const Evaluation(formId: '')),
        currentEmployeeProvider.overrideWith(
            (ref) async => const Employee(id: 'HR-EMP-1', name: 'JOHN', designation: '')),
      ],
      child: const MaterialApp(home: Scaffold(body: EvaluationScreen())),
    ));
    await tester.pumpAndSettle();

    expect(find.text('No evaluation form assigned yet'), findsOneWidget);
    expect(find.textContaining('Evaluation Form'), findsNothing);
  });

  test('attendance: records + holidays of the month', () async {
    final (repo, _) = repositoryWith({
      'GET /api/resource/Attendance': (_) => data([
            {'attendance_date': '2026-11-02', 'status': 'Present',
              'in_time': '2026-11-02 09:15:00', 'out_time': '2026-11-02 18:10:00'},
            {'attendance_date': '2026-11-03', 'status': 'On Leave', 'leave_type': 'Sick Leave'},
          ]),
      'GET /api/method/hrms.api.get_holidays_for_employee': (_) => message([
            {'holiday_date': '2026-11-11', 'description': 'Diwali'},
            {'holiday_date': '2026-12-25', 'description': 'Christmas'},
          ]),
    });

    final logs = await repo.attendance.fetchAttendance(year: 2026, month: 11);
    final byDay = {for (final l in logs) l.date.day: l};

    expect(byDay.keys, unorderedEquals([2, 3, 11]));
    expect(byDay[2]!.checkIn, '09:15');
    expect(byDay[3]!.status, AttendanceStatus.absent);
    expect(byDay[3]!.note, 'On Leave (Sick Leave)');
    expect(byDay[11]!.status, AttendanceStatus.holiday);
  });

  test('evaluation: backend field names are mapped both ways', () async {
    Map<String, dynamic>? sent;
    final (repo, _) = repositoryWith({
      'GET /api/method/essdee_attendance.api.get_evaluation_forms': (_) => message([
            {
              'name': 'EE-00237', 'status': 'Draft',
              'questions': [
                {'criteria': 'Result Ownership', 'description': 'd', 'rating': 4, 'explanation': 'ok'},
                {'criteria': 'Integrity', 'description': 'd', 'rating': 0, 'explanation': null},
              ],
              'key_strengths': 'Flutter', 'areas_of_improvement': '', 'feedback': '',
              'goal_acheivements': [
                {'goalkpi': 'Ship app', 'target': 'v1', 'acheivement': 'done', 'statusapn': 'A'},
              ],
              'future_goals': [],
            },
          ]),
      'POST /api/method/essdee_attendance.api.update_evaluation_form': (options) {
        sent = Map.of(options.data as Map<String, dynamic>);
        return message('Form Saved');
      },
    });

    final evaluation = await repo.evaluation.fetchEvaluation();
    expect(evaluation.formId, 'EE-00237');
    expect(evaluation.ratings, {0: 4});
    expect(evaluation.explanations, {0: 'ok'});
    expect(evaluation.achievements.single.status, 'A');

    await repo.evaluation.saveEvaluation(evaluation);
    expect(sent!['doc_name'], 'EE-00237');
    expect(sent!['submit'], 0);
    // Real lists in a JSON body: the backend calls doc.set() with them directly.
    final answers = sent!['answers'] as List;
    expect(answers.first, {'criteria': 'Result Ownership', 'description': 'd', 'rating': 4, 'explanation': 'ok'});
    expect(sent!['goals'], [
      {'goalkpi': 'Ship app', 'target': 'v1', 'acheivement': 'done', 'statusapn': 'A', 'remarks': ''},
    ]);
  });

  test('evaluation: the server\'s own questions are used, with 4.0 ratings', () async {
    Map<String, dynamic>? sent;
    final (repo, _) = repositoryWith({
      'GET /api/method/essdee_attendance.api.get_evaluation_forms': (_) => message([
            {
              'name': 'EE-9', 'status': 'Draft',
              'questions': [
                {'criteria': 'Safety', 'description': 'Follows the rules.', 'rating': 4.0, 'explanation': 'yes'},
                {'criteria': 'Teamwork', 'description': 'Helps others.', 'rating': 0, 'explanation': ''},
                {'criteria': 'Learning', 'description': 'Picks up new skills.', 'rating': 5, 'explanation': 'a lot'},
              ],
            },
          ]),
      'POST /api/method/essdee_attendance.api.update_evaluation_form': (options) {
        sent = Map.of(options.data as Map<String, dynamic>);
        return message('Form Saved');
      },
    });

    final evaluation = await repo.evaluation.fetchEvaluation();
    expect([for (final q in evaluation.questions) q.criteria], ['Safety', 'Teamwork', 'Learning']);
    expect(evaluation.ratings, {0: 4, 2: 5});
    expect(evaluation.submitProblem, 'Please give a rating and explanation for all 3 sections.');

    await repo.evaluation.saveEvaluation(evaluation);
    expect([for (final a in sent!['answers'] as List) (a as Map)['criteria']], ['Safety', 'Teamwork', 'Learning']);
  });

  test('a new request is checked against my open and approved requests on its days', () async {
    final sent = <String, List>{};
    Object? rows(RequestOptions options, List<Map<String, Object?>> result) {
      sent[options.path.split('/').last] = jsonDecode(options.queryParameters['filters'] as String) as List;
      return data(result);
    }

    final (repo, _) = repositoryWith({
      'GET /api/resource/Leave Application': (o) => rows(o, [
            {'name': 'HR-LAP-9', 'employee': 'HR-EMP-1', 'status': 'Approved', 'docstatus': 1,
              'from_date': '2026-12-12', 'to_date': '2026-12-13', 'half_day': 0},
          ]),
      'GET /api/resource/Essdee Permission Application': (o) => rows(o, []),
      'GET /api/resource/Essdee Punch Request': (o) => rows(o, []),
    });

    final mine = await repo.requests.fetchMyRequestsBetween(DateTime(2026, 12, 13), DateTime(2026, 12, 14));

    expect([for (final r in mine) r.id], ['HR-LAP-9']);
    const mineOpenOrApproved = [['employee', '=', 'HR-EMP-1'], ['status', 'in', ['Open', 'Approved']]];
    expect(sent['Leave Application'],
        [...mineOpenOrApproved, ['from_date', '<=', '2026-12-14'], ['to_date', '>=', '2026-12-13']]);
    expect(sent['Essdee Permission Application'],
        [...mineOpenOrApproved, ['start_date', '<=', '2026-12-14'], ['end_date', '>=', '2026-12-13']]);
    expect(sent['Essdee Punch Request'],
        [...mineOpenOrApproved, ['date_of_miss_punch', 'between', ['2026-12-13', '2026-12-14']]]);
    expect(findConflict(punchOn(DateTime(2026, 12, 13)), mine), 'You are on leave on 13/12/2026.');
  });

  group('errors and retries', () {
    ApiClient clientWith(List<Object> outcomes, List<RequestOptions> calls) {
      final adapter = _ScriptedAdapter(outcomes, calls);
      return ApiClient(Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = adapter)
        ..retryDelays = const [Duration.zero, Duration.zero];
    }

    test('a read retries after no internet, then succeeds', () async {
      final calls = <RequestOptions>[];
      final api = clientWith([DioExceptionType.connectionError, 200], calls);

      expect(await api.get('x'), 'ok');
      expect(calls, hasLength(2));
    });

    test('a read retries on 503 and gives up after 3 tries', () async {
      final calls = <RequestOptions>[];
      final api = clientWith([503, 503, 503, 200], calls);

      await expectLater(api.getList('Leave Application', fields: ['name']),
          throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.server)));
      expect(calls, hasLength(3));
    });

    test('a read that timed out is not retried: the wait is not tripled', () async {
      final calls = <RequestOptions>[];
      final api = clientWith([DioExceptionType.receiveTimeout, 200], calls);

      await expectLater(api.get('x'), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.timeout)));
      expect(calls, hasLength(1));
    });

    test('the update check tries once, so an offline start opens at once', () async {
      final calls = <RequestOptions>[];
      final api = clientWith([DioExceptionType.connectionError, 200], calls)
        ..retryDelays = const [Duration(seconds: 1), Duration(seconds: 2)];
      final watch = Stopwatch()..start();

      await expectLater(AppUpdater(api, const AppDevice(deviceId: 'd', platform: 'Android', appVersion: '1.0.0'))
          .fetchStatus(), throwsA(isA<ApiException>()));
      expect(calls, hasLength(1));
      expect(watch.elapsed, lessThan(const Duration(milliseconds: 500)));
    });

    test('a write is never retried, even on a timeout', () async {
      final calls = <RequestOptions>[];
      final api = clientWith([DioExceptionType.receiveTimeout, 200], calls);

      await expectLater(
          api.post('x', {'a': 1}),
          throwsA(isA<ApiException>()
              .having((e) => e.kind, 'kind', ApiErrorKind.timeout)
              .having((e) => e.message, 'message', contains('too long'))));
      expect(calls, hasLength(1));
    });

    test('500 is not retried and hides the Python exception', () async {
      final calls = <RequestOptions>[];
      final api = clientWith([500], calls);

      await expectLater(
          api.get('x'),
          throwsA(isA<ApiException>()
              .having((e) => e.kind, 'kind', ApiErrorKind.server)
              .having((e) => e.message, 'message', 'Something went wrong on the server. Please try again.')));
      expect(calls, hasLength(1));
    });

    test('403 is a permission error, not an expired session', () async {
      final api = clientWith([403], []);

      await expectLater(
          api.get('x'),
          throwsA(isA<ApiException>()
              .having((e) => e.kind, 'kind', ApiErrorKind.permission)
              .having((e) => e.message, 'message', "You don't have permission to do this.")));
    });

    test('isOffline turns on when unreachable and off at the next answer', () async {
      final api = clientWith([DioExceptionType.connectionError, 403, 200], []);

      await expectLater(api.post('x'), throwsA(isA<ApiException>()));
      expect(api.isOffline.value, isTrue);
      await expectLater(api.post('x'), throwsA(isA<ApiException>())); // reached: 403
      expect(api.isOffline.value, isFalse);
    });

    test('no internet after all retries says so', () async {
      final calls = <RequestOptions>[];
      final api = clientWith(List.filled(3, DioExceptionType.connectionError), calls);

      await expectLater(api.getDoc('Employee', 'HR-EMP-1'),
          throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.noInternet)));
      expect(calls, hasLength(3));
    });
  });

  group('auth', () {
    test('send OTP keeps attempt id; verify saves tokens and sends Bearer', () async {
      final fake = FakeFrappe({
        'POST /api/method/essdee_attendance.api.send_otp': (_) =>
            message({'status': 200, 'attempt_id': 'ATT-1'}),
        'POST /api/method/essdee_attendance.api.verify_otp': (_) => message(
            {'status': 200, 'access_token': 'A1', 'refresh_token': 'R1', 'expires_in': 3600}),
        'GET /api/method/frappe.auth.get_logged_user': (_) => message('emp@essdee.fit'),
      });
      final store = MemoryTokenStore();
      final api = ApiClient(Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = fake,
          tokenStore: store);
      final auth = FrappeAuthService(api);

      expect(await auth.isLoggedIn, isFalse); // no tokens -> no network call
      expect(fake.calls, isEmpty);
      await auth.sendOtp('9876543210');
      await auth.verifyOtp('9876543210', '1234');

      expect(fake.calls.last.data, {'mobile_no': '9876543210', 'otp': '1234', 'attempt_id': 'ATT-1'});
      expect(store.tokens!.refreshToken, 'R1');
      final callsBefore = fake.calls.length;
      expect(await auth.isLoggedIn, isTrue);
      expect(fake.calls.length, callsBefore); // saved tokens -> no network call at startup
      await api.get('frappe.auth.get_logged_user');
      expect(fake.calls.last.headers['Authorization'], 'Bearer A1');
    });

    group('tokens', () {
      const refreshPath = 'POST /api/method/${ApiClient.refreshMethod}';
      const logoutPath = 'POST /api/method/${ApiClient.logoutMethod}';
      const userPath = 'GET /api/method/frappe.auth.get_logged_user';

      Future<(ApiClient, MemoryTokenStore)> loggedIn(FakeFrappe fake) async {
        final store = MemoryTokenStore()
          ..tokens = const AuthTokens(accessToken: 'OLD', refreshToken: 'R1');
        final api = ApiClient(Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = fake,
            tokenStore: store);
        await api.loadTokens();
        return (api, store);
      }

      Object? userRoute(RequestOptions o) => o.headers['Authorization'] == 'Bearer NEW'
          ? message('emp@essdee.fit')
          : (401, {'exc_type': 'AuthenticationError'});

      test('401 -> refresh once -> retry with the new token', () async {
        final fake = FakeFrappe({
          userPath: userRoute,
          refreshPath: (_) => message({'access_token': 'NEW', 'refresh_token': 'R2'}),
        });
        final (api, store) = await loggedIn(fake);

        expect(await api.get('frappe.auth.get_logged_user'), 'emp@essdee.fit');
        expect(store.tokens!.refreshToken, 'R2');
        final refresh = fake.calls.singleWhere((c) => c.path.endsWith(ApiClient.refreshMethod));
        expect(refresh.data, {'refresh_token': 'R1'});
      });

      test('calls failing together share one refresh', () async {
        final fake = FakeFrappe({
          userPath: userRoute,
          refreshPath: (_) => message({'access_token': 'NEW', 'refresh_token': 'R2'}),
        });
        final (api, _) = await loggedIn(fake);

        final results = await Future.wait(
            List.generate(3, (_) => api.get('frappe.auth.get_logged_user')));

        expect(results, everyElement('emp@essdee.fit'));
        expect(fake.calls.where((c) => c.path.endsWith(ApiClient.refreshMethod)), hasLength(1));
      });

      test('refresh rejected -> tokens deleted and session expired', () async {
        var expired = false;
        final fake = FakeFrappe({
          userPath: userRoute,
          refreshPath: (_) => (401, {'exc_type': 'AuthenticationError'}),
        });
        final (api, store) = await loggedIn(fake);
        api.onSessionExpired = () => expired = true;

        await expectLater(api.get('frappe.auth.get_logged_user'),
            throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)));
        expect(expired, isTrue);
        expect(store.tokens, isNull);
        expect(api.hasTokens, isFalse);
      });

      test('logout revokes the refresh token without the access token', () async {
        final fake = FakeFrappe({logoutPath: (_) => message({'status': 200})});
        final (api, store) = await loggedIn(fake);

        await FrappeAuthService(api).logout();

        expect(fake.calls.single.data, {'refresh_token': 'R1'});
        expect(fake.calls.single.headers['Authorization'], isNull);
        expect(store.tokens, isNull);
      });

      test('logout still clears tokens when the server is unreachable', () async {
        final fake = FakeFrappe({logoutPath: (_) => (500, {'exception': 'down'})});
        final (api, store) = await loggedIn(fake);

        await FrappeAuthService(api).logout();

        expect(store.tokens, isNull);
      });
    });

    test('dev login picks that user\'s API token; logout removes it', () async {
      final fake = FakeFrappe({'GET /api/method/frappe.auth.get_logged_user': (_) => message('x')});
      final api = ApiClient(Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = fake);
      final dev = FrappeAuthService(api,
          devUsers: FrappeAuthService.parseDevUsers('00000=k0:s0;00002=k2:s2'));

      expect(() => dev.verifyOtp('00002', '1111'), throwsA(isA<ApiException>()));
      await dev.sendOtp('00002');
      await dev.verifyOtp('00002', '0000');
      expect(await dev.isLoggedIn, isTrue);
      await api.get('frappe.auth.get_logged_user');
      expect(fake.calls.single.headers['Authorization'], 'token k2:s2');

      await dev.logout();
      expect(await dev.isLoggedIn, isFalse);
      await api.get('frappe.auth.get_logged_user');
      expect(fake.calls.last.headers['Authorization'], isNull);
      // A mobile without a dev token goes to the real send_otp.
      expect(() => dev.sendOtp('00001'), throwsA(isA<ApiException>()));
    });

    test('backend error inside a 200 response becomes ApiException', () async {
      final fake = FakeFrappe({
        'POST /api/method/essdee_attendance.api.send_otp': (_) =>
            message({'status': 500, 'err_message': 'OTP Generation Failed'}),
      });
      final auth = FrappeAuthService(ApiClient(Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = fake));

      expect(
        () => auth.sendOtp('9876543210'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'OTP Generation Failed')),
      );
    });

    test('Frappe _server_messages are shown as the error text', () async {
      final fake = FakeFrappe({
        'GET /api/method/x': (_) => (417, {
              '_server_messages': jsonEncode([jsonEncode({'message': '<b>Leave</b> overlaps'})]),
            }),
      });
      final api = ApiClient(Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = fake);

      expect(() => api.get('x'),
          throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Leave overlaps')));
    });
  });
}

HrRequest punchOn(DateTime day) => HrRequest(
    id: 'new', category: RequestCategory.missPunch, employee: 'JOHN', employeeId: 'HR-EMP-1', fromDate: day,
    punchTime: '09:00');
