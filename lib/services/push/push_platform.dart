import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../constants/app_colors.dart';
import 'firebase_options.dart';

/// One push as the app needs it: its data, and the banner text when it has one.
class PushMessage {
  final String id;
  final Map<String, dynamic> data;
  final String? title;
  final String? body;

  const PushMessage({required this.id, this.data = const {}, this.title, this.body});

  bool get hasBanner => title != null || body != null;
}

/// The phone side of pushes (Firebase Messaging and local banners); faked in tests.
abstract interface class PushPlatform {
  /// Prepares Firebase and the banners; [onBannerTap] gets a tapped banner's payload.
  Future<void> setUp(void Function(String? payload) onBannerTap);

  /// False when the user turned notifications off.
  Future<bool> requestPermission();

  /// The push or banner that opened the closed app, as its data.
  Future<Map<String, dynamic>?> getLaunchData();

  /// iOS gives no FCM token until APNs has given the phone one; true elsewhere.
  Future<bool> waitForApnsToken();

  Future<String?> getToken();

  /// FCM then answers UNREGISTERED to the server, which drops the device; the next getToken is new.
  Future<void> deleteToken();

  Stream<String> get tokenRefresh;

  /// Pushes that arrive while the app is open.
  Stream<PushMessage> get foregroundMessages;

  /// Data of system notifications tapped while the app was in the background.
  Stream<Map<String, dynamic>> get openedMessages;

  /// Android shows nothing for foreground pushes by itself.
  void showBanner(PushMessage message, {required String payload});
}

/// [payload] is the JSON of a push's data, as saved on a banner.
Map<String, dynamic> decodePushPayload(String? payload) =>
    payload == null || payload.isEmpty ? const {} : jsonDecode(payload) as Map<String, dynamic>;

class FirebasePushPlatform implements PushPlatform {
  /// High importance so Android shows a banner; AndroidManifest makes it FCM's default channel.
  static const channel = AndroidNotificationChannel(
    'requests',
    'Requests',
    description: 'New requests and approvals',
    importance: Importance.high,
  );

  final _banners = FlutterLocalNotificationsPlugin();
  bool _isSetUp = false;

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  @override
  Future<void> setUp(void Function(String? payload) onBannerTap) async {
    if (_isSetUp) return;
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: EssdeeFirebaseOptions.currentPlatform);
    }
    await _banners.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) => onBannerTap(response.payload),
    );
    await _banners
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
    // iOS shows foreground pushes itself with these options.
    await _messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
    _isSetUp = true;
  }

  @override
  Future<bool> requestPermission() async =>
      (await _messaging.requestPermission()).authorizationStatus != AuthorizationStatus.denied;

  @override
  Future<Map<String, dynamic>?> getLaunchData() async {
    final push = await _messaging.getInitialMessage();
    if (push != null) return push.data;
    final details = await _banners.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return decodePushPayload(details.notificationResponse?.payload);
  }

  @override
  Future<bool> waitForApnsToken() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return true;
    for (var attempt = 0; attempt < 10; attempt++) {
      if (await _messaging.getAPNSToken() != null) return true;
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    debugPrint('No APNs token: check the Push Notifications capability.');
    return false;
  }

  // frappe_fcm needs FCM registration tokens, not installation ids.
  @override
  // ignore: deprecated_member_use
  Future<String?> getToken() => _messaging.getToken();

  @override
  // ignore: deprecated_member_use
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get tokenRefresh => _messaging.onTokenRefresh;

  @override
  Stream<PushMessage> get foregroundMessages => FirebaseMessaging.onMessage.map(
        (m) => PushMessage(
          id: m.messageId ?? '',
          data: m.data,
          title: m.notification?.title,
          body: m.notification?.body,
        ),
      );

  @override
  Stream<Map<String, dynamic>> get openedMessages => FirebaseMessaging.onMessageOpenedApp.map((m) => m.data);

  @override
  void showBanner(PushMessage message, {required String payload}) {
    _banners.show(
      id: message.id.hashCode,
      title: message.title,
      body: message.body,
      payload: payload,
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
}
