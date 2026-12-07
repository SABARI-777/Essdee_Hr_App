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

/// No API_BASE_URL -> sample data. Flavors and dev logins: see README.
Future<void> main() async {
  final config = AppConfig.fromEnvironment()..validate();

  WidgetsFlutterBinding.ensureInitialized();
  // Not on web, where every page reload would show the splash again.
  if (!kIsWeb) runApp(const SplashScreen());
  final minimumLaunchTime = Future<void>.delayed(kIsWeb ? Duration.zero : const Duration(milliseconds: 1200));
  final storage = await SharedPrefsStorage.open();

  final List<Override> overrides;
  if (config.usesSampleData) {
    overrides = [appServicesProvider.overrideWithValue(AppServices.sample(storage: storage))];
  } else {
    final device = await AppDevice.load();
    final api = await ApiClient.create(baseUrl: config.apiBaseUrl, siteName: config.siteName, device: device);
    // Refresh token rejected (15 days unused, revoked, user disabled).
    api.onSessionExpired = () => AppRouter.router.go('/login');
    api.onUpdateRequired = () => AppRouter.router.go('/update');
    api.onDeviceInactive =
        (message) => AppRouter.router.go(Uri(path: '/login', queryParameters: {'notice': message}).toString());
    final updater = device == null ? null : AppUpdater(api, device);
    final server = AppServices.frappe(api,
        storage: storage, devUsers: FrappeAuthService.parseDevUsers(config.devUsers));
    final auth = ReviewDemoAuthService(server.auth, storage);
    overrides = serverOverrides(
      auth: auth,
      server: server,
      demo: AppServices.sample(storage: storage),
      isServerOffline: api.isOffline,
    )..add(appUpdaterProvider.overrideWithValue(updater));
    if (await auth.isLoggedIn) {
      AppRouter.router.go('/home');
      if (!auth.isActive.value) unawaited(server.push.start());
    }
    if (updater != null && await isUpdateRequired(updater)) AppRouter.router.go('/update');
  }

  await minimumLaunchTime;

  runApp(
    ProviderScope(
      retry: noProviderRetry,
      overrides: overrides,
      child: MyApp(showStagingBanner: config.isStaging),
    ),
  );
}

/// Asked before the first screen, so an old app is stopped even before login.
/// Offline or slow: open normally; the server still refuses old versions later.
Future<bool> isUpdateRequired(AppUpdater updater) async {
  try {
    final release = await updater.fetchStatus().timeout(const Duration(seconds: 5));
    return release.updateRequired;
  } catch (e) {
    debugPrint('Could not check the app version: $e');
    return false;
  }
}
