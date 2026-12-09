import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/router/app_router.dart';
import 'package:essdee_hr/models/hr_notification.dart';
import 'package:essdee_hr/models/hr_request.dart';
import 'package:essdee_hr/models/request_history_query.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'frappe_repository_test.dart' show FakeFrappe, baseRoutes, data;
import 'package:essdee_hr/services/services.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/providers/core/paged.dart';
import 'package:essdee_hr/providers/requests/request_providers.dart';
import 'package:essdee_hr/widgets/feedback/skeleton.dart';

/// Sample requests with a [total]-item history and hooks to count, fail or hold pages.
class _HistoryRequests extends SampleRequestService {
  final int total;
  final List<int> starts = [];
  bool failNext = false;
  Completer<void>? hold;

  _HistoryRequests(this.total) : super(SampleData());

  static HrRequest request(int i) => HrRequest(
        id: 'REQ-$i',
        category: RequestCategory.leave,
        employee: 'JOHN',
        employeeId: 'EE-00237',
        status: RequestStatus.approved,
        fromDate: DateTime(2026, 1, 1).subtract(Duration(days: i)),
        reason: 'Request $i',
      );

  @override
  Future<PageResult<HrRequest>> fetchRequestHistory(RequestHistoryQuery query,
      {required int start, required int limit}) async {
    starts.add(start);
    await hold?.future;
    if (failNext) {
      failNext = false;
      throw const ApiException('Cannot reach the server.', kind: ApiErrorKind.noInternet);
    }
    final end = (start + limit).clamp(0, total);
    return PageResult(
      items: [for (var i = start; i < end; i++) request(i)],
      nextStart: end,
      hasMore: end < total,
    );
  }
}

/// [total] pending requests waiting for me, all in one response like the server.
class _PendingTeam extends SampleRequestService {
  final int total;

  _PendingTeam(this.total) : super(SampleData());

  @override
  Future<List<HrRequest>> fetchTeamRequests({RequestCategory? category}) async => [
        for (var i = 0; i < total; i++)
          HrRequest(
            id: 'TEAM-$i',
            category: RequestCategory.leave,
            employee: 'EMP $i',
            employeeId: 'E-$i',
            status: RequestStatus.pending,
            fromDate: DateTime(2026, 11, 1),
            reason: 'Reason $i',
          ),
      ];
}

/// [total] update notifications, all in one list like the app builds them.
class _ManyNotifications extends SampleNotificationService {
  final int total;

  _ManyNotifications(this.total) : super(SampleData());

  @override
  Future<List<HrNotification>> fetchNotifications({LoadedLists? loaded}) async => [
        for (var i = 0; i < total; i++)
          HrNotification(
            id: 'update:N$i',
            kind: NotificationKind.update,
            createdAt: DateTime(2026, 11, 30).subtract(Duration(days: i)),
            requestId: 'N$i',
            category: RequestCategory.leave,
            employee: 'JOHN',
            status: RequestStatus.approved,
          ),
      ];
}

const _query = RequestHistoryQuery(source: RequestHistorySource.mine, category: RequestCategory.leave);

void main() {
  group('PagedNotifier', () {
    late _HistoryRequests repository;
    late ProviderContainer container;

    ProviderContainer containerFor(_HistoryRequests repo) {
      final c = ProviderContainer(overrides: [requestServiceProvider.overrideWithValue(repo)]);
      addTearDown(c.dispose);
      c.listen(requestHistoryProvider(_query), (_, _) {});
      return c;
    }

    setUp(() {
      repository = _HistoryRequests(45);
      container = containerFor(repository);
    });

    test('loads 20 at a time until the end', () async {
      final notifier = container.read(requestHistoryProvider(_query).notifier);
      var page = await container.read(requestHistoryProvider(_query).future);
      expect(page.items, hasLength(20));
      expect(page.hasMore, isTrue);

      await notifier.loadMore();
      await notifier.loadMore();
      page = container.read(requestHistoryProvider(_query)).requireValue;
      expect(page.items, hasLength(45));
      expect(page.items.last.id, 'REQ-44');
      expect(page.hasMore, isFalse);

      await notifier.loadMore(); // at the end: no request
      expect(repository.starts, [0, 20, 40]);
    });

    test('many loadMore calls at once fetch the next page once', () async {
      final notifier = container.read(requestHistoryProvider(_query).notifier);
      await container.read(requestHistoryProvider(_query).future);

      await Future.wait([notifier.loadMore(), notifier.loadMore(), notifier.loadMore()]);

      expect(repository.starts, [0, 20]);
    });

    test('a failed page keeps the items; Retry loads it', () async {
      final notifier = container.read(requestHistoryProvider(_query).notifier);
      await container.read(requestHistoryProvider(_query).future);

      repository.failNext = true;
      await notifier.loadMore();
      var page = container.read(requestHistoryProvider(_query)).requireValue;
      expect(page.items, hasLength(20));
      expect(page.loadMoreError, isA<ApiException>());

      await notifier.loadMore(); // no automatic retry after an error
      expect(repository.starts, [0, 20]);

      await notifier.retryLoadMore();
      page = container.read(requestHistoryProvider(_query)).requireValue;
      expect(page.items, hasLength(40));
      expect(page.loadMoreError, isNull);
    });

    test('a page that arrives after a refresh is dropped', () async {
      final notifier = container.read(requestHistoryProvider(_query).notifier);
      await container.read(requestHistoryProvider(_query).future);

      repository.hold = Completer();
      final loading = notifier.loadMore();
      final refreshed = container.refresh(requestHistoryProvider(_query).future);
      repository.hold!.complete();
      await Future.wait([loading, refreshed]);

      final page = container.read(requestHistoryProvider(_query)).requireValue;
      expect(page.items, hasLength(20)); // page one again, not 40
      expect(page.items.first.id, 'REQ-0');
    });
  });

  group('Frappe history', () {
    test('sends paging and filters; next start counts skipped rows', () async {
      RequestOptions? sent;
      final fake = FakeFrappe({
        ...baseRoutes(),
        'GET /api/resource/Leave Application': (options) {
          sent = options;
          return data([
            for (var i = 0; i < 20; i++)
              {'name': 'HR-LAP-$i', 'employee_name': 'EMMA', 'status': 'Approved',
                // A cancelled approved leave is skipped by the parser.
                'docstatus': i == 0 ? 2 : 1, 'from_date': '2026-10-01', 'leave_approver': 'john@essdee.fit'},
          ]);
        },
      });
      final repo = AppServices.frappe(
          ApiClient(Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = fake));

      final page = await repo.requests.fetchRequestHistory(
        RequestHistoryQuery(
          source: RequestHistorySource.reviewed,
          category: RequestCategory.leave,
          status: RequestStatus.approved,
          employeeName: 'EMMA',
          from: DateTime(2026, 10, 1),
          to: DateTime(2026, 10, 31),
        ),
        start: 40,
        limit: 20,
      );

      final params = sent!.queryParameters;
      expect(params['limit_start'], 40);
      expect(params['limit_page_length'], 20);
      expect(params['order_by'], 'from_date desc, name desc');
      expect(jsonDecode(params['filters'] as String), [
        ['leave_approver', '=', 'john@essdee.fit'],
        ['employee', '!=', 'HR-EMP-1'],
        ['status', 'in', ['Approved']],
        ['employee_name', '=', 'EMMA'],
        ['from_date', '>=', '2026-10-01'],
        ['from_date', '<=', '2026-10-31'],
      ]);
      expect(page.items, hasLength(19));
      expect(page.nextStart, 60); // 20 rows read, not 19 shown
      expect(page.hasMore, isTrue);
    });
  });

  group('My Requests tab', () {
    Future<void> openRecents(WidgetTester tester, _HistoryRequests repository) async {
      tester.view.physicalSize = const Size(420, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        retry: noProviderRetry,
        overrides: [requestServiceProvider.overrideWithValue(repository)],
        child: const MyApp(),
      ));
      AppRouter.router.go('/home');
      await tester.pumpAndSettle();
      AppRouter.router.go('/my-requests');
      await tester.pumpAndSettle();
      addTearDown(() => AppRouter.router.go('/login'));
    }

    testWidgets('scrolling to the end loads the next page', (tester) async {
      final repository = _HistoryRequests(45);
      await openRecents(tester, repository);
      expect(repository.starts, [0]);

      // Hold page two, so its loading placeholder stays on screen to find.
      final hold = repository.hold = Completer<void>();
      await tester.scrollUntilVisible(find.byType(SkeletonTile), 400,
          scrollable: find.byType(Scrollable).last);
      await tester.pump();
      hold.complete();
      await tester.pump(const Duration(milliseconds: 100));

      expect(repository.starts.take(2), [0, 20]);
      expect(repository.starts.toSet(), hasLength(repository.starts.length));
    });

    testWidgets('a failed page shows Retry under the list', (tester) async {
      final repository = _HistoryRequests(45);
      await openRecents(tester, repository);

      repository.failNext = true;
      await tester.scrollUntilVisible(find.text('Retry'), 400, scrollable: find.byType(Scrollable).last);
      await tester.pumpAndSettle();
      expect(find.text('Cannot reach the server.'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsNothing);
      expect(repository.starts, [0, 20, 20]);
    });

    testWidgets('changing the status chip asks the server again', (tester) async {
      final repository = _HistoryRequests(5);
      await openRecents(tester, repository);

      await tester.tap(find.byTooltip('Filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rejected'));
      await tester.pumpAndSettle();

      expect(repository.starts, [0, 0]); // a new list from page one
    });

    testWidgets('going back to a filter already seen uses the 5-minute cache', (tester) async {
      final repository = _HistoryRequests(5);
      await openRecents(tester, repository);

      for (final option in ['Rejected', 'All', 'Rejected']) {
        await tester.tap(find.byTooltip('Filter'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(option).last);
        await tester.pumpAndSettle();
      }

      expect(repository.starts, [0, 0]); // All and Rejected loaded once each
    });
  });

  group('Team Requests tab', () {
    testWidgets('shows 20 pending requests, then 20 more on scroll', (tester) async {
      tester.view.physicalSize = const Size(420, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        retry: noProviderRetry,
        overrides: [requestServiceProvider.overrideWithValue(_PendingTeam(45))],
        child: const MyApp(),
      ));
      AppRouter.router.go('/team-requests');
      await tester.pumpAndSettle();
      addTearDown(() => AppRouter.router.go('/login'));

      final list = find.byType(Scrollable).last;
      expect(find.text('Approval requests'), findsOneWidget);
      expect(find.text('View List ›'), findsNothing);

      int rows() =>
          (tester.widget<ListView>(find.byType(ListView).last).childrenDelegate as SliverChildBuilderDelegate)
              .childCount!;
      expect(rows(), 21); // 20 requests + the "loading more" footer

      await tester.scrollUntilVisible(find.text('EMP 44'), 400, scrollable: list);
      await tester.pumpAndSettle();
      expect(find.text('EMP 44'), findsOneWidget); // the whole list in the end
      expect(rows(), 46); // 45 + footer
    });
  });

  testWidgets('Notifications: 20 at a time, 20 more on scroll; a new tab starts again', (tester) async {
    tester.view.physicalSize = const Size(420, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      retry: noProviderRetry,
      overrides: [notificationServiceProvider.overrideWithValue(_ManyNotifications(45))],
      child: const MyApp(),
    ));
    AppRouter.router.go('/home');
    await tester.pumpAndSettle();
    AppRouter.router.push('/notifications');
    await tester.pumpAndSettle();
    addTearDown(() => AppRouter.router.go('/login'));

    int rows() =>
        (tester.widget<ListView>(find.byType(ListView).last).childrenDelegate as SliverChildBuilderDelegate)
            .childCount!;
    expect(rows(), 21); // 20 + the "loading more" footer

    await tester.scrollUntilVisible(find.textContaining('17/10/2026') /* the 45th, last one */, 400, scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    expect(rows(), greaterThan(21));

    await tester.tap(find.text('Updates'));
    await tester.pumpAndSettle();
    expect(rows(), 21); // back to the first 20
  });

  test('a row that shifted onto the next page is not shown twice', () {
    const first = PagedState(items: ['A', 'B'], nextStart: 2, hasMore: true);
    final next = first.append(const PageResult(items: ['B', 'C'], nextStart: 4, hasMore: false), (id) => id);
    expect(next.items, ['A', 'B', 'C']);
  });
}
