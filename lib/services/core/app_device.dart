import 'dart:math';

import 'package:android_id/android_id.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// This phone as the server sees it: sent as headers on every request.
class AppDevice {
  static const _idKey = 'device_id';

  final String deviceId;
  final String platform; // "Android" or "iOS", as the server expects
  final String appVersion; // pubspec.yaml version, e.g. 1.2.0
  /// Model, OS and screen details, saved in Essdee HR Device at login.
  final Map<String, Object?> info;

  const AppDevice({required this.deviceId, required this.platform, required this.appVersion, this.info = const {}});

  Map<String, String> get headers => {
        'X-Device-Id': deviceId,
        'X-App-Version': appVersion,
      };

  /// null in the browser and on desktop: only phones are checked.
  static Future<AppDevice?> load({FlutterSecureStorage storage = const FlutterSecureStorage()}) async {
    final platform = switch (defaultTargetPlatform) {
      _ when kIsWeb => null,
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      _ => null,
    };
    if (platform == null) return null;
    final package = await PackageInfo.fromPlatform();
    return AppDevice(
      deviceId: await _deviceId(storage),
      platform: platform,
      appVersion: package.version,
      info: {
        'device_type': 'Mobile',
        'os': platform,
        'platform': platform,
        'touch_support': true,
        ...await _systemInfo(package.buildNumber),
        ..._screenInfo(),
      },
    );
  }

  /// Stays the same after the app is uninstalled and installed again.
  /// Android: the system's ANDROID_ID, reset only by a factory reset.
  /// iOS: a random id kept in the Keychain, which iOS keeps after uninstall.
  static Future<String> _deviceId(FlutterSecureStorage storage) async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidId = await const AndroidId().getId();
      if (androidId != null && androidId.isNotEmpty) return androidId;
    }
    final saved = await storage.read(key: _idKey);
    if (saved != null) return saved;
    final random = Random.secure();
    final id = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    await storage.write(key: _idKey, value: id);
    return id;
  }

  static Future<Map<String, Object?>> _systemInfo(String buildNumber) async {
    final plugin = DeviceInfoPlugin();
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = await plugin.androidInfo;
      return {
        'device_model': android.model,
        'os_version': android.version.release,
        'system_info': {
          'manufacturer': android.manufacturer,
          'brand': android.brand,
          'sdk': android.version.sdkInt,
          'is_physical_device': android.isPhysicalDevice,
          'app_build': buildNumber,
        },
        'device_info_dump': android.data,
      };
    }
    final ios = await plugin.iosInfo;
    return {
      'device_model': ios.modelName,
      'os_version': ios.systemVersion,
      'system_info': {
        'manufacturer': 'Apple',
        'machine': ios.utsname.machine,
        'is_physical_device': ios.isPhysicalDevice,
        'app_build': buildNumber,
      },
      'device_info_dump': ios.data,
    };
  }

  static Map<String, Object?> _screenInfo() {
    final dispatcher = PlatformDispatcher.instance;
    final view = dispatcher.implicitView;
    final pixels = view?.physicalSize;
    final logical = view == null ? null : view.physicalSize / view.devicePixelRatio;
    return {
      'screen': pixels == null ? null : '${pixels.width.round()}x${pixels.height.round()}',
      'viewport': logical == null ? null : '${logical.width.round()}x${logical.height.round()}',
      'pixel_ratio': view?.devicePixelRatio,
      'language': dispatcher.locale.toLanguageTag(),
      'timezone': DateTime.now().timeZoneName,
    };
  }
}
