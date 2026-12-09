import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';

import '../../constants/app_colors.dart';
import '../core/api_client.dart';
import 'firebase_options.dart';

abstract interface class PushService {
  Future<void> start();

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
  Future<void> start() async {}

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

  /// High importance so Android shows a banner; AndroidManifest makes it FCM's default channel.
  static const channel = AndroidNotificationChannel(
    'requests',
    'Requests',
    description: 'New requests and approvals',
    importance: Importance.high,
  );

  final ApiClient _api;
  final _foreground = StreamController<void>.broadcast();
  final _opened = OpenedPushes();
  final _subscriptions = <StreamSubscription<Object?>>[];
  final _banners = FlutterLocalNotificationsPlugin();
  bool _bannersReady = false;
  String? _token;
  // Bumped by stop(), so a start() still awaiting cannot register after logout.
  int _session = 0;
  bool _isRunning = false;

  FcmPushService(this._api);

  /// Android and iOS only; elsewhere the app runs without pushes.
  static PushService forPlatform(ApiClient api) =>
      EssdeeFirebaseOptions.currentPlatform == null ? const NoPushService() : FcmPushService(api);

  @override
  Stream<void> get foregroundMessages => _foreground.stream;

  @override
  Stream<Map<String, dynamic>> get openedMessages => _opened.stream;

  @override
  Future<void> start() async {
    final session = ++_session;
    _isRunning = true;
    bool stopped() => session != _session;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: EssdeeFirebaseOptions.currentPlatform);
      }
      final messaging = FirebaseMessaging.instance;
      await _setUpBanners(messaging);
      final settings = await messaging.requestPermission();
      if (stopped()) return;
      // Register even when denied: the user may allow pushes later in Settings.
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('Notifications are off for this app; enable them in Settings.');
      }
      _listen(messaging);
      // Before the token calls, so a slow network does not hold up opening the tapped request.
      final launch = (await messaging.getInitialMessage())?.data ?? await _bannerLaunch();
      if (stopped()) return;
      if (launch != null) _opened.addLaunch(launch);
      if (defaultTargetPlatform == TargetPlatform.iOS && !await _hasApnsToken(messaging)) return;
      // frappe_fcm needs FCM registration tokens, not installation ids.
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (token != null && !stopped()) await _register(token);
    } catch (e) {
      debugPrint('Push notifications not started: $e');
    }
  }

  /// iOS gives no FCM token until APNs has given the phone one.
  static Future<bool> _hasApnsToken(FirebaseMessaging messaging) async {
    for (var attempt = 0; attempt < 10; attempt++) {
      if (await messaging.getAPNSToken() != null) return true;
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    debugPrint('No APNs token: check the Push Notifications capability.');
    return false;
  }

  /// A foreground banner (shown by this app) that was tapped while the app was closed.
  Future<Map<String, dynamic>?> _bannerLaunch() async {
    final details = await _banners.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return _decode(details.notificationResponse?.payload);
  }

  void _listen(FirebaseMessaging messaging) {
    if (_subscriptions.isNotEmpty) return;
    _subscriptions
      // ignore: deprecated_member_use
      ..add(messaging.onTokenRefresh.listen((token) => _register(token).catchError((Object e) {
            debugPrint('New push token not registered: $e');
          })))
      ..add(FirebaseMessaging.onMessage.listen((message) {
        _showBanner(message);
        _foreground.add(null);
      }))
      ..add(FirebaseMessaging.onMessageOpenedApp.listen((message) => _opened.add(message.data)));
  }

  /// Android shows nothing for foreground pushes by itself.
  Future<void> _setUpBanners(FirebaseMessaging messaging) async {
    if (_bannersReady) return;
    await _banners.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        if (_isRunning) _opened.add(_decode(response.payload));
      },
    );
    await _banners
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
    // iOS shows foreground pushes itself with these options.
    await messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
    _bannersReady = true;
  }

  static Map<String, dynamic> _decode(String? payload) =>
      payload == null || payload.isEmpty ? const {} : jsonDecode(payload) as Map<String, dynamic>;

  void _showBanner(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null || defaultTargetPlatform != TargetPlatform.android) return;
    _banners.show(
      id: message.messageId.hashCode,
      title: notification.title,
      body: notification.body,
      payload: jsonEncode(message.data),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
          color: AppColors.accent,
        ),
      ),
    );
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
      debugPrint('Push token not removed on the server: $e');
    }
  }
}
