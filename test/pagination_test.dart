import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/core/routes/app_router.dart';
import 'package:essdee_hr/data/api/api_client.dart';
import 'package:essdee_hr/data/hr_repository.dart';
import 'package:essdee_hr/models/hr_request.dart';
import 'package:essdee_hr/models/request_history_query.dart';
import 'package:essdee_hr/providers/hr_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'frappe_repository_test.dart' show FakeFrappe, baseRoutes, data;
import 'package:essdee_hr/data/frappe/frappe_hr_repository.dart';

/// Sample repository whose history has [total] requests, served from a
/// list, with hooks to count, fail or hold page requests.
class _HistoryRepository extends HrRepository {
  final int total;
  final List<int> starts = [];
  bool failNext = false;
  Completer<void>? hold;

  _HistoryRepository(this.total);

  static HrRequest request(int i) => HrRequest(
        id: 'REQ-$i',
        category: RequestCategory.leave,
        employee: 'SABARI',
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

const _query = RequestHistoryQuery(source: RequestHistorySource.mine, category: RequestCategory.leave);

void main() {
  group('PagedNotifier', () {
    late _HistoryRepository repository;
    late ProviderContainer container;

    ProviderContainer containerFor(_HistoryRepository repo) {
      final c = ProviderContainer(overrides: [hrRepositoryProvider.overrideWithValue(repo)]);
      addTearDown(c.dispose);
      c.listen(requestHistoryProvider(_query), (_, _) {}); // keep it alive
      return c;
    }

    setUp(() {
      repository = _HistoryRepository(45);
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
              {'name': 'HR-LAP-$i', 'employee_name': 'PRIYA', 'status': 'Approved',
                // A cancelled approved leave is skipped by the parser.
                'docstatus': i == 0 ? 2 : 1, 'from_date': '2026-10-01', 'leave_approver': 'sabari@essdee.fit'},
          ]);
        },
      });
      final repo = FrappeHrRepository(
          ApiClient(Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = fake));

      final page = await repo.fetchRequestHistory(
        RequestHistoryQuery(
          source: RequestHistorySource.reviewed,
          category: RequestCategory.leave,
          status: RequestStatus.approved,
          employeeName: 'PRIYA',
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
        ['leave_approver', '=', 'sabari@essdee.fit'],
        ['employee', '!=', 'HR-EMP-1'],
        ['status', 'in', ['Approved']],
        ['employee_name', '=', 'PRIYA'],
        ['from_date', '>=', '2026-10-01'],
        ['from_date', '<=', '2026-10-31'],
      ]);
      expect(page.items, hasLength(19));
      expect(page.nextStart, 60); // 20 rows read, not 19 shown
      expect(page.hasMore, isTrue);
    });
  });

  group('Recents screen', () {
    Future<void> openRecents(WidgetTester tester, _HistoryRepository repository) async {
      tester.view.physicalSize = const Size(420, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        retry: noProviderRetry,
        overrides: [hrRepositoryProvider.overrideWithValue(repository)],
        child: const MyApp(),
      ));
      AppRouter.router.go('/home');
      await tester.pumpAndSettle();
      AppRouter.router.push('/requests/list/recents/leave');
      await tester.pumpAndSettle();
      addTearDown(() => AppRouter.router.go('/login'));
    }

    testWidgets('scrolling to the end loads the next page', (tester) async {
      final repository = _HistoryRepository(45);
      await openRecents(tester, repository);
      expect(repository.starts, [0]);

      // The footer spinner coming into view asks for the next page.
      await tester.scrollUntilVisible(find.byType(CircularProgressIndicator), 400,
          scrollable: find.byType(Scrollable).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(repository.starts.take(2), [0, 20]);
      expect(repository.starts.toSet(), hasLength(repository.starts.length)); // no page twice
    });

    testWidgets('a failed page shows Retry under the list', (tester) async {
      final repository = _HistoryRepository(45);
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
      final repository = _HistoryRepository(5);
      await openRecents(tester, repository);

      await tester.tap(find.text('Rejected'));
      await tester.pumpAndSettle();

      expect(repository.starts, [0, 0]); // a new list from page one
    });
  });
}
