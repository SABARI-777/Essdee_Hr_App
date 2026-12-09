import 'dart:async';

import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/providers/core/session_actions.dart';
import 'package:essdee_hr/router/app_router.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Recorder {
  final calls = <String>[];
}

class _FakePush implements PushService {
  final _Recorder recorder;
  final foreground = StreamController<void>.broadcast();
  final opened = StreamController<Map<String, dynamic>>.broadcast();

  _FakePush(this.recorder);

  @override
  Future<void> start({bool afterLogin = false}) async =>
      recorder.calls.add(afterLogin ? 'push start after login' : 'push start');

  @override
  Future<void> stop() async => recorder.calls.add('push stop');

  @override
  Stream<void> get foregroundMessages => foreground.stream;

  @override
  Stream<Map<String, dynamic>> get openedMessages => opened.stream;
}

class _RecordingAuth extends SampleAuthService {
  final _Recorder recorder;

  _RecordingAuth(this.recorder);

  @override
  Future<void> logout() async => recorder.calls.add('logout');
}

void main() {
  late _Recorder recorder;
  late _FakePush push;

  setUp(() {
    recorder = _Recorder();
    push = _FakePush(recorder);
  });

  Future<WidgetRef> pumpSession(WidgetTester tester) async {
    late WidgetRef widgetRef;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        pushServiceProvider.overrideWithValue(push),
        authServiceProvider.overrideWithValue(_RecordingAuth(recorder)),
      ],
      child: MaterialApp(home: Consumer(builder: (context, ref, _) {
        widgetRef = ref;
        return const SizedBox();
      })),
    ));
    return widgetRef;
  }

  testWidgets('login starts pushes for the user', (tester) async {
    final ref = await pumpSession(tester);
    SessionActions(ref).onLoggedIn();
    await tester.pump();
    expect(recorder.calls, ['push start after login']); // a launch push from before the login is dropped
  });

  testWidgets('logout removes the push token before the session ends', (tester) async {
    final ref = await pumpSession(tester);
    await SessionActions(ref).logOut();
    expect(recorder.calls, ['push stop', 'logout']);
  });

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    AppRouter.router.go('/home');
    await tester.pumpWidget(ProviderScope(
      overrides: [pushServiceProvider.overrideWithValue(push)],
      child: const MyApp(),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('tapping a push about my request opens that request', (tester) async {
    await pumpApp(tester);

    push.opened.add({'doctype': 'Leave Application', 'name': 'L101'});
    await tester.pumpAndSettle();

    expect(AppRouter.router.state.uri.path, '/request/L101');
  });

  testWidgets('tapping a push about a request waiting for me opens it with Approve and Reject', (tester) async {
    await pumpApp(tester);

    push.opened.add({'doctype': 'Leave Application', 'name': 'LA0'});
    await tester.pumpAndSettle();

    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
  });

  testWidgets('a push for a deleted request opens the notifications list', (tester) async {
    await pumpApp(tester);

    push.opened.add({'doctype': 'Leave Application', 'name': 'GONE-1'});
    await tester.pumpAndSettle();

    expect(AppRouter.router.state.uri.path, '/notifications');
    expect(find.text('This request is no longer available.'), findsOneWidget);
  });

  testWidgets('a push without a request opens the notifications list', (tester) async {
    await pumpApp(tester);

    push.opened.add({});
    await tester.pumpAndSettle();

    expect(AppRouter.router.state.uri.path, '/notifications');
  });
}
