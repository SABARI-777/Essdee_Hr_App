import 'package:flutter/foundation.dart';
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

  /// Frappe may send booleans as 1/0.
  factory AppRelease.fromJson(Map<String, dynamic> json) => AppRelease(
        updateRequired: json['update_required'] == true || json['update_required'] == 1,
        appVersion: json['app_version']?.toString(),
        storeLink: json['store_link']?.toString(),
        message: json['message']?.toString(),
      );
}

/// Google Play's in-app update; replaced in tests.
class PlayUpdates {
  const PlayUpdates();

  Future<AppUpdateInfo> checkForUpdate() => InAppUpdate.checkForUpdate();
  Future<AppUpdateResult> performImmediateUpdate() => InAppUpdate.performImmediateUpdate();
}

/// What Play did with the update request.
enum PlayUpdateOutcome { installed, cancelled, unavailable }

/// Asks the server whether this version may run, and installs the update.
class AppUpdater {
  final ApiClient api;
  final AppDevice device;
  final PlayUpdates play;

  AppUpdater(this.api, this.device, {this.play = const PlayUpdates()});

  AppRelease? _startupRelease;

  /// The startup check's answer, so the update screen doesn't ask the server again.
  void keepForUpdateScreen(AppRelease release) => _startupRelease = release;

  /// Given once; Try again on the update screen asks the server.
  AppRelease? takeStartupRelease() {
    final release = _startupRelease;
    _startupRelease = null;
    return release;
  }

  /// The only places the Update button may open.
  static const storeHosts = {'play.google.com', 'apps.apple.com', 'itunes.apple.com'};

  /// A guest call: an outdated app often also has an expired token. One try: startup goes on
  /// without the answer (the server still refuses old versions), the update screen has Try again.
  Future<AppRelease> fetchStatus() async => AppRelease.fromJson(await api.getAsGuest(
        'essdee_attendance.mobile_device.get_app_status',
        {'platform': device.platform, 'app_version': device.appVersion},
        retry: false,
      ) as Map<String, dynamic>);

  /// Android: Play's in-app update, which installs and restarts the app.
  /// Otherwise (iOS, or not installed from Play) the store page opens.
  Future<void> update(AppRelease release) async {
    if (device.platform == 'Android') {
      final outcome = await installFromPlay();
      if (outcome == PlayUpdateOutcome.installed) return;
      if (outcome == PlayUpdateOutcome.cancelled) {
        throw const ApiException('The update was cancelled. Tap Update to try again.');
      }
    }
    final url = storeUri(release.storeLink, packageName: device.packageName);
    if (url == null && storeUri(release.storeLink) != null) {
      // The staging app is a separate app: the production store page would not update it.
      throw const ApiException("This build can't be updated from the store. Please install the new build.");
    }
    if (url == null) throw const ApiException('No update link is set up yet. Please contact HR.');
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw const ApiException("Couldn't open the store. Please update the app from the store.");
    }
  }

  /// HTTPS links to the Play Store or App Store only, so a wrong link cannot open anything else.
  /// With [packageName], a Play link must be this app's own page (its id is [packageName]).
  static Uri? storeUri(String? link, {String packageName = ''}) {
    final url = Uri.tryParse(link?.trim() ?? '');
    if (url == null || url.scheme != 'https' || !storeHosts.contains(url.host)) return null;
    final isOtherApp =
        url.host == 'play.google.com' && packageName.isNotEmpty && url.queryParameters['id'] != packageName;
    return isOtherApp ? null : url;
  }

  Future<PlayUpdateOutcome> installFromPlay() async {
    try {
      final info = await play.checkForUpdate();
      final canStart = info.updateAvailability == UpdateAvailability.developerTriggeredUpdateInProgress ||
          (info.updateAvailability == UpdateAvailability.updateAvailable && info.immediateUpdateAllowed);
      if (!canStart) return PlayUpdateOutcome.unavailable;
      return switch (await play.performImmediateUpdate()) {
        AppUpdateResult.success => PlayUpdateOutcome.installed,
        AppUpdateResult.userDeniedUpdate => PlayUpdateOutcome.cancelled,
        AppUpdateResult.inAppUpdateFailed => PlayUpdateOutcome.unavailable,
      };
    } catch (e) {
      // Not installed from Play (e.g. a shared APK), or no Play services: use the store link.
      debugPrint('In-app update unavailable: $e');
      return PlayUpdateOutcome.unavailable;
    }
  }
}
