import 'package:flutter/services.dart' show appFlavor;

enum AppFlavor { staging, prod }

/// Build settings from `--dart-define-from-file`; the flavor comes from `--flavor`.
class AppConfig {
  final AppFlavor flavor;

  /// No trailing slash. Empty -> sample data.
  final String apiBaseUrl;

  /// Sent as the Host header when one bench serves many sites.
  final String siteName;

  /// "00000=key:secret;..." development logins. Never in prod.
  final String devUsers;

  /// REVIEW_DEMO: the 9999999999 / 1234 login on sample data, for App Store and Play reviewers.
  final bool hasReviewDemo;

  const AppConfig({
    required this.flavor,
    this.apiBaseUrl = '',
    this.siteName = '',
    this.devUsers = '',
    this.hasReviewDemo = false,
  });

  factory AppConfig.fromEnvironment() => AppConfig(
        flavor: resolveFlavor(native: appFlavor, configured: const String.fromEnvironment('APP_FLAVOR')),
        apiBaseUrl: const String.fromEnvironment('API_BASE_URL'),
        siteName: const String.fromEnvironment('SITE_NAME'),
        devUsers: const String.fromEnvironment('DEV_USERS'),
        hasReviewDemo: const bool.fromEnvironment('REVIEW_DEMO'),
      );

  /// [native] is Android's `--flavor`; [configured] is APP_FLAVOR from config/*.json,
  /// which iOS, web and desktop rely on. Neither (tests, plain `flutter run`) -> staging.
  static AppFlavor resolveFlavor({required String? native, required String configured}) {
    AppFlavor? parse(String name) => name.isEmpty
        ? null
        : AppFlavor.values.asNameMap()[name] ?? (throw StateError('Unknown flavor "$name"'));
    final fromBuild = parse(native ?? '');
    final fromConfig = parse(configured);
    if (fromBuild != null && fromConfig != null && fromBuild != fromConfig) {
      throw StateError('--flavor $native does not match APP_FLAVOR $configured in the config file');
    }
    return fromBuild ?? fromConfig ?? AppFlavor.staging;
  }

  bool get isStaging => flavor == AppFlavor.staging;

  bool get usesSampleData => apiBaseUrl.isEmpty;

  /// Fails a broken prod build at startup instead of shipping sample data or dev logins.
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
