import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'constants/app_config.dart';
import 'router/app_router.dart';
import 'screens/splash/splash_screen.dart';
import 'providers/core/review_demo_overrides.dart';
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

  final List<Override> overrides;
  if (config.usesSampleData) {
    overrides = [appServicesProvider.overrideWithValue(AppServices.sample(storage: storage))];
  } else {
    final api = await ApiClient.create(baseUrl: config.apiBaseUrl, siteName: config.siteName);
    // Refresh token rejected (15 days unused, revoked, user disabled).
    api.onSessionExpired = () => AppRouter.router.go('/login');
    final server = AppServices.frappe(api,
        storage: storage, devUsers: FrappeAuthService.parseDevUsers(config.devUsers));
    final auth = ReviewDemoAuthService(server.auth, storage);
    overrides = serverOverrides(
      auth: auth,
      server: server,
      demo: AppServices.sample(storage: storage),
      isServerOffline: api.isOffline,
    );
    // Saved tokens (or the demo login) -> skip the login screen.
    if (await auth.isLoggedIn) {
      AppRouter.router.go('/home');
      if (!auth.isActive.value) unawaited(server.push.start());
    }
  }

  await minimumLaunchTime;

  // ProviderScope stores the state of all Riverpod providers.
  // The overrides choose sample or real backend for the whole app.
  runApp(
    ProviderScope(
      retry: noProviderRetry,
      overrides: overrides,
      child: MyApp(showStagingBanner: config.isStaging),
    ),
  );
}
