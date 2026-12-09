import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records the server calls; answers every one with "ok".
class _Server implements HttpClientAdapter {
  final posts = <(String, Map<String, dynamic>)>[];
  bool isDown = false;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    final method = options.path.replaceFirst('/api/method/', '');
    posts.add((method, Map.of(options.data as Map<String, dynamic>)));
    if (isDown) {
      return ResponseBody.fromString(jsonEncode({'exception': 'down'}), 500,
          headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
    }
    return ResponseBody.fromString(jsonEncode({'message': 'ok'}), 200,
        headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
  }

  @override
  void close({bool force = false}) {}

  List<String> get methods => [for (final (method, _) in posts) method];
}

/// The phone side, driven by the test.
class _FakePlatform implements PushPlatform {
  bool isAllowed = true;
  bool hasApnsToken = true;
  Map<String, dynamic>? launchData;
  Completer<String?> token = Completer()..complete('token-1');
  Object? setUpError;
  void Function(String? payload)? tapBanner;
  final banners = <(PushMessage, String)>[];
  final refresh = StreamController<String>.broadcast();
  final foreground = StreamController<PushMessage>.broadcast();
  final opened = StreamController<Map<String, dynamic>>.broadcast();

  @override
  Future<void> setUp(void Function(String? payload) onBannerTap) async {
    if (setUpError != null) throw setUpError!;
    tapBanner = onBannerTap;
  }

  @override
  Future<bool> requestPermission() async => isAllowed;

  @override
  Future<Map<String, dynamic>?> getLaunchData() async => launchData;

  @override
  Future<bool> waitForApnsToken() async => hasApnsToken;

  @override
  Future<String?> getToken() => token.future;

  int deletes = 0;

  @override
  Future<void> deleteToken() async => deletes++;

  @override
  Stream<String> get tokenRefresh => refresh.stream;

  @override
  Stream<PushMessage> get foregroundMessages => foreground.stream;

  @override
  Stream<Map<String, dynamic>> get openedMessages => opened.stream;

  @override
  void showBanner(PushMessage message, {required String payload}) => banners.add((message, payload));
}

void main() {
  late _Server server;
  late _FakePlatform phone;
  late FcmPushService push;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    server = _Server();
    phone = _FakePlatform();
    final api = ApiClient(Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = server);
    push = FcmPushService(api, platform: phone);
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  const leave = {'doctype': 'Leave Application', 'name': 'HR-LAP-1'};

  test('start registers the phone\'s token; stop removes it', () async {
    await push.start();
    expect(server.methods, ['frappe_fcm.api.register_device']);
    expect(server.posts.single.$2, {'token': 'token-1', 'platform': 'Android', 'app_name': 'essdee_hr'});

    await push.stop();
    expect(server.methods.last, 'frappe_fcm.api.remove_device');
    expect(server.posts.last.$2, {'token': 'token-1'});
  });

  test('when the server cannot remove the token (session already ended), the phone deletes it', () async {
    await push.start();
    server.isDown = true;
    await push.stop();
    expect(server.methods.last, 'frappe_fcm.api.remove_device');
    expect(phone.deletes, 1);
  });

  test('a normal logout keeps the phone token: the server removed it', () async {
    await push.start();
    await push.stop();
    expect(phone.deletes, 0);
  });

  test('an iPhone registers as iOS', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await push.start();
    expect(server.posts.single.$2['platform'], 'iOS');
  });

  test('notifications turned off: the token is still registered for when they are allowed', () async {
    phone.isAllowed = false;
    await push.start();
    expect(server.methods, ['frappe_fcm.api.register_device']);
  });

  test('an iPhone without an APNs token registers nothing', () async {
    phone.hasApnsToken = false;
    await push.start();
    expect(server.posts, isEmpty);
  });

  test('logout while start waits for the token: nothing is registered', () async {
    phone.token = Completer();
    final starting = push.start();
    await Future<void>.delayed(Duration.zero);
    await push.stop();

    phone.token.complete('late-token');
    await starting;
    expect(server.posts, isEmpty);
  });

  test('a broken Firebase setup leaves the app running without pushes', () async {
    phone.setUpError = Exception('no Google Play services');
    await push.start(); // does not throw
    expect(server.posts, isEmpty);
  });

  test('a new token from Firebase is registered; a failed one does not crash', () async {
    await push.start();
    phone.refresh.add('token-2');
    await pumpEventQueue();
    expect(server.posts.last.$2['token'], 'token-2');

    server.isDown = true;
    phone.refresh.add('token-3'); // the error is logged, not thrown
    await pumpEventQueue();
    server.isDown = false;

    await push.stop();
    expect(server.methods.last, 'frappe_fcm.api.remove_device');
    expect(server.posts.last.$2, {'token': 'token-3'});
  });

  test('stop cancels the listeners: later pushes and tokens are ignored', () async {
    await push.start();
    await push.stop();
    final before = server.posts.length;
    var foreground = 0;
    push.foregroundMessages.listen((_) => foreground++);

    phone.refresh.add('token-4');
    phone.foreground.add(const PushMessage(id: '1', title: 'New request'));
    await pumpEventQueue();

    expect(server.posts.length, before);
    expect(foreground, 0);
  });

  test('a push while the app is open shows a banner with its data and refreshes the screens', () async {
    await push.start();
    var foreground = 0;
    push.foregroundMessages.listen((_) => foreground++);

    phone.foreground.add(const PushMessage(id: '7', data: leave, title: 'Leave request', body: 'From JOHN'));
    phone.foreground.add(const PushMessage(id: '8', data: {'kind': 'silent'})); // data only
    await Future<void>.delayed(Duration.zero);

    expect(foreground, 2);
    expect(phone.banners, hasLength(1));
    expect(phone.banners.single.$1.title, 'Leave request');
    expect(jsonDecode(phone.banners.single.$2), leave);
  });

  test('iOS shows foreground pushes itself, so the app adds no banner', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await push.start();
    phone.foreground.add(const PushMessage(id: '7', title: 'Leave request'));
    await Future<void>.delayed(Duration.zero);
    expect(phone.banners, isEmpty);
  });

  test('tapping a banner or a background notification opens its request', () async {
    await push.start();
    final opened = <Map<String, dynamic>>[];
    push.openedMessages.listen(opened.add);
    await pumpEventQueue();

    phone.tapBanner!(jsonEncode(leave));
    phone.opened.add({'doctype': 'Essdee Punch Request', 'name': 'EPR-1'});
    phone.tapBanner!(null); // a banner without data opens the list
    await Future<void>.delayed(Duration.zero);

    expect(opened, unorderedEquals([leave, {'doctype': 'Essdee Punch Request', 'name': 'EPR-1'}, <String, dynamic>{}]));
  });

  test('a banner tapped after logout is ignored', () async {
    await push.start();
    final opened = <Map<String, dynamic>>[];
    push.openedMessages.listen(opened.add);
    await pumpEventQueue();
    await push.stop();

    phone.tapBanner!(jsonEncode(leave));
    await Future<void>.delayed(Duration.zero);
    expect(opened, isEmpty);
  });

  test('the push that opened the closed app reaches the first listener', () async {
    phone.launchData = leave;
    await push.start(); // found before the shell listens

    expect(await push.openedMessages.first, leave);
  });

  test('a launch push not opened before logout does not open for the next user', () async {
    phone.launchData = leave;
    await push.start();
    await push.stop();

    final opened = <Map<String, dynamic>>[];
    push.openedMessages.listen(opened.add);
    await Future<void>.delayed(Duration.zero);
    expect(opened, isEmpty);
  });

  test('a push tapped while logged out does not open for whoever logs in next', () async {
    phone.launchData = leave; // tapped on the login screen's closed app
    await push.start(afterLogin: true);

    final opened = <Map<String, dynamic>>[];
    push.openedMessages.listen(opened.add);
    await Future<void>.delayed(Duration.zero);
    expect(opened, isEmpty);
  });

  test('banner payloads decode to their data; empty means none', () {
    expect(decodePushPayload(jsonEncode(leave)), leave);
    expect(decodePushPayload(''), isEmpty);
    expect(decodePushPayload(null), isEmpty);
  });
}
