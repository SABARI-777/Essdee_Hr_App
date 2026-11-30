import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import 'firebase_options.dart';

/// Push notifications for the logged-in user.
abstract interface class PushService {
  /// Ask permission, then register this phone's token for the user.
  Future<void> start();

  /// Remove this phone's token from the server (before logout).
  Future<void> stop();

  /// A push arrived while the app was open (refresh the lists).
  Stream<void> get foregroundMessages;

  /// The user tapped a push that opened the app.
  Stream<void> get openedMessages;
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
  Stream<void> get openedMessages => const Stream.empty();
}

/// Firebase Cloud Messaging, tokens stored by the frappe_fcm app.
class FcmPushService implements PushService {
  static const appName = 'essdee_hr';

  /// High importance: Android shows these as a banner at the top of the
  /// screen. AndroidManifest makes it FCM's default channel.
  static const channel = AndroidNotificationChannel(
    'requests',
    'Requests',
    description: 'New requests and approvals',
    importance: Importance.high,
  );

  final ApiClient _api;
  final _foreground = StreamController<void>.broadcast();
  final _opened = StreamController<void>.broadcast();
  final _subscriptions = <StreamSubscription<Object?>>[];
  final _banners = FlutterLocalNotificationsPlugin();
  bool _bannersReady = false;
  String? _token;

  FcmPushService(this._api);

  /// Android and iOS only; elsewhere the app runs without pushes.
  static PushService forPlatform(ApiClient api) =>
      EssdeeFirebaseOptions.currentPlatform == null ? const NoPushService() : FcmPushService(api);

  @override
  Stream<void> get foregroundMessages => _foreground.stream;

  @override
  Stream<void> get openedMessages => _opened.stream;

  @override
  Future<void> start() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: EssdeeFirebaseOptions.currentPlatform);
      }
      final messaging = FirebaseMessaging.instance;
      await _setUpBanners(messaging);
      final settings = await messaging.requestPermission();
      // Register even when denied: Android asks at most twice, and pushes
      // start showing as soon as the user allows them in Settings.
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('Notifications are off for this app; enable them in Settings.');
      }
      _listen(messaging);
      // frappe_fcm sends to FCM registration tokens (HTTP v1 message.token);
      // register()/onRegistered return installation ids instead.
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (token != null) await _register(token);
      if (await messaging.getInitialMessage() != null) _opened.add(null);
    } catch (e) {
      // Pushes are optional: the app works without them.
      debugPrint('Push notifications not started: $e');
    }
  }

  void _listen(FirebaseMessaging messaging) {
    if (_subscriptions.isNotEmpty) return;
    _subscriptions
      // ignore: deprecated_member_use
      ..add(messaging.onTokenRefresh.listen(_register))
      ..add(FirebaseMessaging.onMessage.listen((message) {
        _showBanner(message);
        _foreground.add(null);
      }))
      ..add(FirebaseMessaging.onMessageOpenedApp.listen((_) => _opened.add(null)));
  }

  /// The channel, and banners for pushes that arrive while the app is open
  /// (Android shows nothing for those by itself).
  Future<void> _setUpBanners(FirebaseMessaging messaging) async {
    if (_bannersReady) return;
    await _banners.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/launcher_icon'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (_) => _opened.add(null),
    );
    await _banners
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
    // iOS shows foreground pushes itself with these options.
    await messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
    _bannersReady = true;
  }

  void _showBanner(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null || defaultTargetPlatform != TargetPlatform.android) return;
    _banners.show(
      id: message.messageId.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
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
