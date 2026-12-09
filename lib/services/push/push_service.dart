import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import 'firebase_options.dart';
import 'push_platform.dart';

abstract interface class PushService {
  /// [afterLogin]: a push that opened the app was tapped before this login, so it may be
  /// someone else's; it is dropped. Otherwise (a saved session) it opens.
  Future<void> start({bool afterLogin = false});

  /// Remove this phone's token from the server (before logout).
  Future<void> stop();

  Stream<void> get foregroundMessages;

  /// The tapped push's data, e.g. {doctype: Leave Application, name: HR-LAP-1}.
  Stream<Map<String, dynamic>> get openedMessages;
}

/// Sample data, demo login, web and desktop: no pushes.
class NoPushService implements PushService {
  const NoPushService();

  @override
  Future<void> start({bool afterLogin = false}) async {}

  @override
  Future<void> stop() async {}

  @override
  Stream<void> get foregroundMessages => const Stream.empty();

  @override
  Stream<Map<String, dynamic>> get openedMessages => const Stream.empty();
}

/// Tapped pushes. The push that started a closed app can be found before or after the shell
/// listens, so it is sent now when someone listens, or kept for the first listener.
class OpenedPushes {
  final _taps = StreamController<Map<String, dynamic>>.broadcast();
  Map<String, dynamic>? _launch;

  void add(Map<String, dynamic> data) => _taps.add(data);

  void addLaunch(Map<String, dynamic> data) {
    if (_taps.hasListener) {
      _taps.add(data);
    } else {
      _launch = data;
    }
  }

  /// Logout: a push tapped before it must not open in the next user's session.
  void clearLaunch() => _launch = null;

  Stream<Map<String, dynamic>> get stream async* {
    final launch = _launch;
    _launch = null;
    if (launch != null) yield launch;
    yield* _taps.stream;
  }
}

/// Firebase Cloud Messaging, tokens stored by the frappe_fcm app.
class FcmPushService implements PushService {
  static const appName = 'essdee_hr';

  final ApiClient _api;
  final PushPlatform _platform;
  final _foreground = StreamController<void>.broadcast();
  final _opened = OpenedPushes();
  final _subscriptions = <StreamSubscription<Object?>>[];
  String? _token;
  // Bumped by stop(), so a start() still awaiting cannot register after logout.
  int _session = 0;
  bool _isRunning = false;

  FcmPushService(this._api, {PushPlatform? platform}) : _platform = platform ?? FirebasePushPlatform();

  /// Android and iOS only; elsewhere the app runs without pushes.
  static PushService forPlatform(ApiClient api) =>
      EssdeeFirebaseOptions.currentPlatform == null ? const NoPushService() : FcmPushService(api);

  @override
  Stream<void> get foregroundMessages => _foreground.stream;

  @override
  Stream<Map<String, dynamic>> get openedMessages => _opened.stream;

  @override
  Future<void> start({bool afterLogin = false}) async {
    final session = ++_session;
    _isRunning = true;
    bool stopped() => session != _session;
    try {
      await _platform.setUp((payload) {
        if (_isRunning) _opened.add(decodePushPayload(payload));
      });
      final isAllowed = await _platform.requestPermission();
      if (stopped()) return;
      // Register even when denied: the user may allow pushes later in Settings.
      if (!isAllowed) debugPrint('Notifications are off for this app; enable them in Settings.');
      _listen();
      // Before the token calls, so a slow network does not hold up opening the tapped request.
      // Read even after a login: Firebase hands it out once, so it can't open later either.
      final launch = await _platform.getLaunchData();
      if (stopped()) return;
      if (launch != null && !afterLogin) _opened.addLaunch(launch);
      if (!await _platform.waitForApnsToken()) return;
      final token = await _platform.getToken();
      if (token != null && !stopped()) await _register(token);
    } catch (e) {
      debugPrint('Push notifications not started: $e');
    }
  }

  void _listen() {
    if (_subscriptions.isNotEmpty) return;
    _subscriptions
      ..add(_platform.tokenRefresh.listen((token) => _register(token).catchError((Object e) {
            debugPrint('New push token not registered: $e');
          })))
      ..add(_platform.foregroundMessages.listen((message) {
        if (message.hasBanner && defaultTargetPlatform == TargetPlatform.android) {
          _platform.showBanner(message, payload: jsonEncode(message.data));
        }
        _foreground.add(null);
      }))
      ..add(_platform.openedMessages.listen(_opened.add));
  }

  Future<void> _register(String token) async {
    _token = token;
    await _api.post('frappe_fcm.api.register_device', {
      'token': token,
      'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'iOS' : 'Android',
      'app_name': appName,
    });
  }

  @override
  Future<void> stop() async {
    _session++;
    _isRunning = false;
    _opened.clearLaunch();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    final token = _token;
    _token = null;
    if (token == null) return;
    try {
      await _api.post('frappe_fcm.api.remove_device', {'token': token});
    } on ApiException catch (e) {
      // E.g. the server already ended the session, so this call has no login. Without the token
      // on the phone, FCM refuses the server's next push to it and the server drops the device.
      debugPrint('Push token not removed on the server, deleting it on the phone: $e');
      await _platform.deleteToken().catchError((Object e) => debugPrint('Push token not deleted: $e'));
    }
  }
}
