import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/router/app_router.dart';
import 'package:essdee_hr/models/employee.dart';
import 'package:essdee_hr/models/hr_notification.dart';
import 'package:essdee_hr/models/hr_request.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';

class _FakeEmployee extends SampleEmployeeService {
  _FakeEmployee() : super(SampleData());

  @override
  Future<Employee> fetchCurrentEmployee() async => Employee(
        id: 'EE-1',
        name: 'KARTHIKEYAN',
        designation: 'Intern',
        lastPunch: DateTime(2026, 10, 21, 13, 50),
        hasTeam: true,
      );
}

class _FakeRequests extends SampleRequestService {
  final List<HrRequest> requests;
  bool fail = false;
  _FakeRequests(this.requests) : super(SampleData());

  @override
  Future<List<HrRequest>> fetchMyRequests({RequestCategory? category}) async {
    if (fail) throw const ApiException('Cannot reach the server.', kind: ApiErrorKind.noInternet);
    return [for (final r in requests) if (category == null || r.category == category) r];
  }
}

class _FakeNotifications extends SampleNotificationService {
  final int unread;
  _FakeNotifications(this.unread) : super(SampleData());

  @override
  Future<List<HrNotification>> fetchNotifications({LoadedLists? loaded}) async => [
        for (var i = 0; i < unread; i++)
          HrNotification(id: 'evaluation:$i', kind: NotificationKind.evaluation, createdAt: DateTime(2026)),
      ];
}

AppServices fakeServices({required List<HrRequest> requests, int unread = 0}) {
  final sample = AppServices.sample();
  return AppServices(
    auth: sample.auth,
    employee: _FakeEmployee(),
    requests: _FakeRequests(requests),
    attendance: sample.attendance,
    evaluation: sample.evaluation,
    notifications: _FakeNotifications(unread),
  );
}

HrRequest leave(String id, {RequestStatus status = RequestStatus.pending}) =>
    HrRequest(
      id: id,
      category: RequestCategory.leave,
      employee: 'KARTHIKEYAN',
      employeeId: 'EE-1',
      type: 'Casual Leave $id',
      fromDate: DateTime(2026, 10, 22),
      toDate: DateTime(2026, 10, 22),
      status: status,
    );

void main() {
  setUp(() => AppRouter.router.go('/login'));

  Future<void> pumpAppAtHome(WidgetTester tester, AppServices repo) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appServicesProvider.overrideWithValue(repo)],
        child: const MyApp(),
      ),
    );
    AppRouter.router.go('/home');
    await tester.pumpAndSettle();
  }

  testWidgets('OTP Login button opens the home screen', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(
            fakeServices(requests: [leave('A')]),
          ),
        ],
        child: const MyApp(),
      ),
    );

    await tester.enterText(find.byType(TextFormField), '9876543210');
    await tester.tap(find.text('Send OTP'));
    await tester.pumpAndSettle();

    for (int i = 0; i < 4; i++) {
      await tester.enterText(find.byType(TextField).at(i), '${i + 1}');
      await tester.pump();
    }
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.text('Essdee HR'), findsOneWidget);
    expect(find.text('Hey, KARTHIKEYAN 👋'), findsOneWidget);
    expect(find.text('Last Punch was at 01:50 pm'), findsOneWidget);
  });

  testWidgets('shows shortcuts, drafts grouped by category, max 3 + View List',
      (tester) async {
    final repo = fakeServices(requests: [
      leave('A'), leave('B'), leave('C'), leave('D'), // 4 leaves -> View List
      HrRequest(
        id: 'P1',
        category: RequestCategory.permission,
        employee: 'KARTHIKEYAN',
        employeeId: 'EE-1',
        type: 'Personal Permission',
        fromDate: DateTime(2026, 10, 23),
        startTime: '14:00',
        endTime: '15:00',
      ),
      leave('DONE', status: RequestStatus.approved), // must NOT appear
    ]);
    await pumpAppAtHome(tester, repo);

    for (final label in ['Leave', 'Permission', 'Miss Punch', 'Comp Off']) {
      expect(find.text(label), findsOneWidget, reason: 'shortcut $label');
    }
    expect(find.text('Your Drafts'), findsOneWidget);
    expect(find.text('Leave requests'), findsOneWidget);
    expect(find.text('Permission requests'), findsOneWidget);
    expect(find.text('Miss Punch requests'), findsNothing);

    // Only first 3 leaves shown, View List appears once (leave group only).
    expect(find.text('Casual Leave A'), findsOneWidget);
    expect(find.text('Casual Leave C'), findsOneWidget);
    expect(find.text('Casual Leave D'), findsNothing);
    expect(find.text('View List ›'), findsOneWidget);

    expect(find.text('Casual Leave DONE'), findsNothing);

    expect(find.text('22 Oct · 1 day'), findsNWidgets(3));
    expect(find.text('23 Oct · 02:00 PM–03:00 PM'), findsOneWidget);
  });

  testWidgets('empty state when there are no pending requests', (tester) async {
    await pumpAppAtHome(tester, fakeServices(requests: []));

    expect(find.text('No pending requests'), findsOneWidget);
    expect(find.text('Your Drafts'), findsNothing);
  });

  testWidgets('bell shows red dot only when there are unread notifications',
      (tester) async {
    await pumpAppAtHome(tester, fakeServices(requests: [], unread: 2));
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
  });

  testWidgets('no red dot when there are no unread notifications',
      (tester) async {
    await pumpAppAtHome(tester, fakeServices(requests: [], unread: 0));
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
  });

  testWidgets('bottom navigation switches tabs and title', (tester) async {
    await pumpAppAtHome(tester, fakeServices(requests: []));

    await tester.tap(find.text('My Requests'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'My Requests'), findsOneWidget);
    expect(find.byTooltip('Filter'), findsOneWidget);

    await tester.tap(find.text('Team Requests'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Team Requests'), findsOneWidget);
    expect(find.text('Approval requests'), findsOneWidget);

    await tester.tap(find.text('Evaluation'));
    await tester.pumpAndSettle();
    expect(find.text('Evaluation Forms'), findsOneWidget);
    expect(find.text('Your Evaluations'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Hey, KARTHIKEYAN 👋'), findsOneWidget);
  });

  testWidgets('tapping a shortcut opens the new request form', (tester) async {
    await pumpAppAtHome(tester, fakeServices(requests: []));

    await tester.tap(find.text('Permission'));
    await tester.pumpAndSettle();
    expect(find.text('New Permission Application'), findsOneWidget);
    expect(find.text('Permission details'), findsOneWidget);
  });

  testWidgets('tapping a draft opens it in the form', (tester) async {
    await pumpAppAtHome(tester, fakeServices(requests: [leave('A')]));

    await tester.tap(find.text('Casual Leave A'));
    await tester.pumpAndSettle();
    expect(find.text('Leave Application'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
  });

  testWidgets('bell opens notifications, avatar opens profile', (tester) async {
    await pumpAppAtHome(tester, fakeServices(requests: []));

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.text('Mark all read'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Attendance log'), findsOneWidget);
    expect(find.text('Log Out'), findsOneWidget);
  });

  testWidgets('small phone (320 wide): no overflow on home', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpAppAtHome(tester, fakeServices(requests: [leave('A')]));
    // Any RenderFlex overflow would make the test fail automatically.
    expect(find.text('Casual Leave A'), findsOneWidget);
  });

  testWidgets('a failed refresh keeps the drafts with a Retry bar; a first load error shows the reason', (tester) async {
    final repo = fakeServices(requests: [leave('A')]);
    await pumpAppAtHome(tester, repo);
    (repo.requests as _FakeRequests).fail = true;

    await tester.fling(find.byType(CustomScrollView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining("Couldn't refresh"), findsOneWidget);
    expect(find.text('Casual Leave A'), findsOneWidget);

    await tester.pumpWidget(const SizedBox()); // a fresh start: nothing loaded yet
    await pumpAppAtHome(tester, repo);
    expect(find.text("Couldn't load your requests"), findsOneWidget);
    expect(find.text('Cannot reach the server.'), findsOneWidget);
  });
}
