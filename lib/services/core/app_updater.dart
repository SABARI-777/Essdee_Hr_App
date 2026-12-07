import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api_client.dart';
import 'app_device.dart';

/// The server's rule for this OS (Essdee App Info).
class AppRelease {
  final bool updateRequired;
  final String? appVersion; // the version phones must run
  final String? storeLink; // Play Store or App Store, by OS
  final String? message;

  const AppRelease({required this.updateRequired, this.appVersion, this.storeLink, this.message});

  factory AppRelease.fromJson(Map<String, dynamic> j) => AppRelease(
        updateRequired: j['update_required'] == true,
        appVersion: j['app_version'] as String?,
        storeLink: j['store_link'] as String?,
        message: j['message'] as String?,
      );
}

/// Asks the server whether this version may run, and installs the update.
class AppUpdater {
  final ApiClient api;
  final AppDevice device;

  AppUpdater(this.api, this.device);

  Future<AppRelease> fetchStatus() async => AppRelease.fromJson(await api.get(
        'essdee_attendance.mobile_device.get_app_status',
        {'platform': device.platform, 'app_version': device.appVersion},
      ) as Map<String, dynamic>);

  /// Android: Play's in-app update, which installs and restarts the app.
  /// Otherwise (iOS, or not installed from Play) the store page opens.
  Future<void> update(AppRelease release) async {
    if (device.platform == 'Android' && await _installFromPlay()) return;
    final url = Uri.tryParse(release.storeLink ?? '');
    if (url == null || !url.hasScheme) {
      throw const ApiException('No update link is set up yet. Please contact HR.');
    }
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw const ApiException("Couldn't open the store. Please update the app from the store.");
    }
  }

  Future<bool> _installFromPlay() async {
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable) return false;
      return await InAppUpdate.performImmediateUpdate() == AppUpdateResult.success;
    } on PlatformException catch (e) {
      // Not installed from Play (e.g. a shared APK): fall back to the store link.
      debugPrint('In-app update unavailable: $e');
      return false;
    }
  }
}
