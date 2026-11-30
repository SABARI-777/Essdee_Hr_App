import 'dart:async';

import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/providers/core/session_actions.dart';
import 'package:essdee_hr/router/app_router.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Records the order of push and login calls.
class _Recorder {
  final calls = <String>[];
}

class _FakePush implements PushService {
  final _Recorder recorder;
  final foreground = StreamController<void>.broadcast();
  final opened = StreamController<void>.broadcast();

  _FakePush(this.recorder);

  @override
  Future<void> start() async => recorder.calls.add('push start');

  @override
  Future<void> stop() async => recorder.calls.add('push stop');

  @override
  Stream<void> get foregroundMessages => foreground.stream;

  @override
  Stream<void> get openedMessages => opened.stream;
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
    expect(recorder.calls, ['push start']);
  });

  testWidgets('logout removes the push token before the session ends', (tester) async {
    final ref = await pumpSession(tester);
    await SessionActions(ref).logOut();
    expect(recorder.calls, ['push stop', 'logout']);
  });

  testWidgets('tapping a push opens the notifications screen', (tester) async {
    AppRouter.router.go('/home');
    await tester.pumpWidget(ProviderScope(
      overrides: [pushServiceProvider.overrideWithValue(push)],
      child: const MyApp(),
    ));
    await tester.pumpAndSettle();

    push.opened.add(null);
    await tester.pumpAndSettle();

    expect(AppRouter.router.state.uri.path, '/notifications');
  });
}
