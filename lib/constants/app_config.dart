import 'package:flutter/services.dart' show appFlavor;

/// Which build: `--flavor staging` or `--flavor prod`.
enum AppFlavor { staging, prod }

/// Build settings, read once at startup. The values come from
/// `--dart-define-from-file=config/<flavor>.json` (and dev_config.json for
/// development logins); the flavor comes from `--flavor`.
class AppConfig {
  final AppFlavor flavor;

  /// e.g. http://192.168.1.10:8002 (no trailing slash). Empty -> sample data.
  final String apiBaseUrl;

  /// Sent as the Host header when one bench serves many sites.
  final String siteName;

  /// "00000=key:secret;..." development logins. Never in prod.
  final String devUsers;

  const AppConfig({
    required this.flavor,
    this.apiBaseUrl = '',
    this.siteName = '',
    this.devUsers = '',
  });

  /// The running build. Web and desktop have no flavor: they count as staging.
  factory AppConfig.fromEnvironment() => AppConfig(
        flavor: appFlavor == 'prod' ? AppFlavor.prod : AppFlavor.staging,
        apiBaseUrl: const String.fromEnvironment('API_BASE_URL'),
        siteName: const String.fromEnvironment('SITE_NAME'),
        devUsers: const String.fromEnvironment('DEV_USERS'),
      );

  bool get isStaging => flavor == AppFlavor.staging;

  /// No server address: the app runs on built-in sample data.
  bool get usesSampleData => apiBaseUrl.isEmpty;

  /// Stops a broken prod build at startup instead of showing sample data
  /// or shipping development logins to real users.
  void validate() {
    if (flavor != AppFlavor.prod) return;
    if (apiBaseUrl.isEmpty) {
      throw StateError('prod build has no API_BASE_URL: fill in config/prod.json');
    }
    if (!apiBaseUrl.startsWith('https://')) {
      throw StateError('prod build must use an https:// API_BASE_URL');
    }
    if (devUsers.isNotEmpty) {
      throw StateError('prod build must not include DEV_USERS (dev_config.json)');
    }
  }
}
