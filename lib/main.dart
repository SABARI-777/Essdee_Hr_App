import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'constants/app_config.dart';
import 'router/app_router.dart';
import 'screens/splash/splash_screen.dart';
import 'providers/core/service_providers.dart';
import 'services/services.dart';

/// Run / build with a flavor and its server config (see README):
///   flutter run --flavor staging --dart-define-from-file=config/staging.json
///   flutter build apk --flavor prod --release --dart-define-from-file=config/prod.json
/// Add --dart-define-from-file=dev_config.json for development logins
/// (mobile 00000..00009 + OTP 0000, staging only).
/// No API_BASE_URL -> the app runs on sample data (no server needed).
Future<void> main() async {
  final config = AppConfig.fromEnvironment()..validate();

  // Needed before using plugins (shared_preferences) ahead of runApp.
  WidgetsFlutterBinding.ensureInitialized();
  // Mobile only: logo + loading after tapping the app icon, replaced by
  // MyApp below. Not on web, where every page reload would show it again.
  if (!kIsWeb) runApp(const SplashScreen());
  // Keep the splash up briefly even when start-up is instant.
  final minimumLaunchTime = Future<void>.delayed(kIsWeb ? Duration.zero : const Duration(milliseconds: 1200));
  final storage = await SharedPrefsStorage.open();

  final AppServices services;
  ApiClient? api;
  if (config.usesSampleData) {
    services = AppServices.sample(storage: storage);
  } else {
    api = await ApiClient.create(baseUrl: config.apiBaseUrl, siteName: config.siteName);
    // Refresh token rejected (30 days unused, revoked, user disabled).
    api.onSessionExpired = () => AppRouter.router.go('/login');
    services = AppServices.frappe(api,
        storage: storage, devUsers: FrappeAuthService.parseDevUsers(config.devUsers));
    // Saved tokens still valid -> skip the login screen.
    if (await services.auth.isLoggedIn) AppRouter.router.go('/home');
  }

  await minimumLaunchTime;

  // ProviderScope stores the state of all Riverpod providers.
  // The overrides choose sample or real backend for the whole app.
  runApp(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        appServicesProvider.overrideWithValue(services),
        if (api != null) isOfflineProvider.overrideWithValue(api.isOffline),
      ],
      child: MyApp(showStagingBanner: config.isStaging),
    ),
  );
}
