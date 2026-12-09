import 'dart:async';

import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/router/app_router.dart';
import 'package:essdee_hr/models/hr_notification.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/providers/notifications/notification_providers.dart';
import 'package:essdee_hr/widgets/feedback/dialogs.dart';
import 'package:essdee_hr/widgets/feedback/async_body.dart';
import 'package:essdee_hr/widgets/feedback/skeleton.dart';

class _CountingNotifications extends SampleNotificationService {
  _CountingNotifications() : super(SampleData());

  int notificationLoads = 0;
  bool failNotifications = false;

  @override
  Future<List<HrNotification>> fetchNotifications({LoadedLists? loaded}) async {
    notificationLoads++;
    if (failNotifications) throw const ApiException('Cannot reach the server.', kind: ApiErrorKind.noInternet);
    return super.fetchNotifications(loaded: loaded);
  }
}

Widget _listScreen(FutureProvider<List<String>> provider, {required VoidCallback onRetry}) =>
    ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) => AsyncBody(
              value: ref.watch(provider),
              onRetry: onRetry,
              onRefresh: () => ref.refresh(provider.future),
              builder: (items) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [for (final i in items) Text(i)],
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  group('AsyncBody', () {
    testWidgets('keeps the data on screen while refreshing', (tester) async {
      var answer = Completer<List<String>>()..complete(['first']);
      final provider = FutureProvider<List<String>>((ref) => answer.future);
      await tester.pumpWidget(_listScreen(provider, onRetry: () {}));
      await tester.pumpAndSettle();

      answer = Completer<List<String>>(); // the refresh hangs
      await tester.fling(find.text('first'), const Offset(0, 300), 1000);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('first'), findsOneWidget);
      expect(find.text("Couldn't load data"), findsNothing);

      answer.complete(['second']);
      await tester.pumpAndSettle();
      expect(find.text('second'), findsOneWidget);
    });

    testWidgets('a failed refresh keeps the data and shows a Retry bar', (tester) async {
      var retried = false;
      var fail = false;
      final provider = FutureProvider<List<String>>((ref) async {
        if (fail) throw const ApiException('Cannot reach the server.', kind: ApiErrorKind.noInternet);
        return ['first'];
      });
      await tester.pumpWidget(_listScreen(provider, onRetry: () => retried = true));
      await tester.pumpAndSettle();

      fail = true;
      await tester.fling(find.text('first'), const Offset(0, 300), 1000);
      await tester.pumpAndSettle();

      expect(find.text('first'), findsOneWidget);
      expect(find.text("Couldn't refresh. Cannot reach the server."), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retried, isTrue);
    });

    testWidgets('first load failure shows the reason and Try again', (tester) async {
      final provider = FutureProvider<List<String>>(
          (ref) async => throw const ApiException('The server is taking too long.', kind: ApiErrorKind.timeout));
      await tester.pumpWidget(_listScreen(provider, onRetry: () {}));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't load data"), findsOneWidget);
      expect(find.text('The server is taking too long.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  testWidgets('pull down on notifications loads them again', (tester) async {
    final repository = _CountingNotifications();
    await tester.pumpWidget(ProviderScope(
      retry: noProviderRetry, // same as main.dart
      overrides: [notificationServiceProvider.overrideWithValue(repository)],
      child: const MyApp(),
    ));
    AppRouter.router.go('/home');
    await tester.pumpAndSettle();
    AppRouter.router.push('/notifications');
    await tester.pumpAndSettle();
    final loadsBefore = repository.notificationLoads;

    repository.failNotifications = true;
    await tester.fling(find.byType(Scrollable).last, const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(repository.notificationLoads, loadsBefore + 1); // one load, no provider retries
    expect(find.textContaining("Couldn't refresh"), findsOneWidget);
    AppRouter.router.go('/login');
  });

  test('the list and the unread count share one load; marking read loads nothing again', () async {
    final repository = _CountingNotifications();
    final container = ProviderContainer(overrides: [notificationServiceProvider.overrideWithValue(repository)]);
    addTearDown(container.dispose);
    container.listen(unreadNotificationCountProvider, (_, _) {});

    final list = await container.read(notificationsProvider.future);
    final unread = await container.read(unreadNotificationCountProvider.future);
    expect(repository.notificationLoads, 1);
    final first = list.firstWhere((n) => !n.read);

    await container.read(notificationsProvider.notifier).markRead([first.id]);

    expect(await container.read(unreadNotificationCountProvider.future), unread - 1);
    expect(repository.notificationLoads, 1);
  });

  testWidgets('runBusy blocks taps until the task ends', (tester) async {
    var taps = 0;
    final task = Completer<void>();
    late BuildContext screen;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) {
        screen = context;
        return Scaffold(body: Center(child: ElevatedButton(onPressed: () => taps++, child: const Text('Approve'))));
      }),
    ));

    final running = runBusy(screen, () => task.future);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Approve'), warnIfMissed: false);
    expect(taps, 0);

    task.complete();
    await running;
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.text('Approve'));
    expect(taps, 1);
  });

  testWidgets('runBusy leaves the new screen alone when the task sends the app elsewhere', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    AppRouter.router.go('/login');
    await tester.pumpAndSettle();
    final login = tester.element(find.byType(Scaffold).first);

    // Like a 426 during Approve: the app is sent to /update.
    await runBusy(login, () async {
      AppRouter.updateRequired.value = true;
      await tester.pumpAndSettle();
    });

    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(AppRouter.router.state.matchedLocation, '/update');
    expect(find.byType(CircularProgressIndicator), findsNothing);
    AppRouter.updateRequired.value = false;
    await tester.pumpAndSettle();
  });

  testWidgets('offline banner shows above every screen while offline', (tester) async {
    final offline = ValueNotifier(false);
    await tester.pumpWidget(ProviderScope(
      overrides: [isOfflineProvider.overrideWithValue(offline)],
      child: const MyApp(),
    ));
    AppRouter.router.go('/login');
    await tester.pumpAndSettle();
    const banner = 'No connection. Pull down to refresh when you are back online.';
    expect(find.text(banner), findsNothing);

    offline.value = true;
    await tester.pump();
    expect(find.text(banner), findsOneWidget);

    offline.value = false;
    await tester.pump();
    expect(find.text(banner), findsNothing);
  });

  testWidgets('going offline and back keeps the open screen and typed input', (tester) async {
    final offline = ValueNotifier(false);
    await tester.pumpWidget(ProviderScope(
      overrides: [isOfflineProvider.overrideWithValue(offline)],
      child: const MyApp(),
    ));
    AppRouter.router.go('/login');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '98765');
    final field = tester.state(find.byType(EditableText).first);
    final router = tester.state(find.byType(Router<Object>));

    offline.value = true;
    await tester.pump();
    offline.value = false;
    await tester.pump();

    expect(tester.state(find.byType(Router<Object>)), same(router));
    expect(tester.state(find.byType(EditableText).first), same(field));
    expect(find.text('98765'), findsOneWidget);
  });

  testWidgets('AsyncBody shows skeleton tiles until data arrives', (tester) async {
    Widget body(AsyncValue<String> value) => MaterialApp(
          home: Scaffold(
            body: AsyncBody(value: value, onRetry: () {}, builder: (text) => Text(text)),
          ),
        );

    await tester.pumpWidget(body(const AsyncLoading()));
    expect(find.byType(SkeletonTile), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.pumpWidget(body(const AsyncData('Loaded')));
    expect(find.byType(SkeletonTile), findsNothing);
    expect(find.text('Loaded'), findsOneWidget);
  });
}
