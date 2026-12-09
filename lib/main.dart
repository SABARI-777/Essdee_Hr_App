import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'constants/app_config.dart';
import 'router/app_router.dart';
import 'screens/splash/splash_screen.dart';
import 'screens/splash/startup_error_screen.dart';
import 'providers/core/review_demo_overrides.dart';
import 'providers/core/service_providers.dart';
import 'providers/core/session_actions.dart';
import 'services/services.dart';
import 'utils/open_file/open_file.dart';

/// No API_BASE_URL -> sample data. Flavors and dev logins: see README.
Future<void> main() async {
  final config = AppConfig.fromEnvironment()..validate();

  WidgetsFlutterBinding.ensureInitialized();
  // Not on web, where every page reload would show the splash again.
  if (!kIsWeb) runApp(const SplashScreen());
  final minimumLaunchTime = Future<void>.delayed(kIsWeb ? Duration.zero : const Duration(milliseconds: 1200));

  final ProviderContainer container;
  try {
    container = await startServices(config);
  } catch (error, stack) {
    // Never leave the app frozen on the splash screen.
    FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'startup'));
    runApp(StartupErrorScreen(onRetry: main));
    return;
  }

  await minimumLaunchTime;

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: MyApp(showStagingBanner: config.isStaging),
    ),
  );
}

/// Opens storage and the server connection, and picks the first screen.
Future<ProviderContainer> startServices(AppConfig config) async {
  final storage = await SharedPrefsStorage.open();
  // Files opened in an earlier run, e.g. when the app was killed before logout.
  unawaited(deleteOpenedFiles());
  if (config.usesSampleData) {
    return ProviderContainer(
      retry: noProviderRetry,
      overrides: [appServicesProvider.overrideWithValue(AppServices.sample(storage: storage))],
    );
  }

  final device = await AppDevice.load();
  final api = await ApiClient.create(baseUrl: config.apiBaseUrl, siteName: config.siteName, device: device);
  final updater = device == null ? null : AppUpdater(api, device);
  final server = AppServices.frappe(api,
      storage: storage, devUsers: FrappeAuthService.parseDevUsers(config.devUsers));
  final demoAuth = config.hasReviewDemo ? ReviewDemoAuthService(server.auth, storage) : null;
  final container = ProviderContainer(
    retry: noProviderRetry,
    overrides: [
      if (demoAuth != null)
        ...serverOverrides(
          auth: demoAuth,
          server: server,
          demo: AppServices.sample(storage: storage),
          isServerOffline: api.isOffline,
        )
      else ...[
        appServicesProvider.overrideWithValue(server),
        isOfflineProvider.overrideWithValue(api.isOffline),
      ],
      appUpdaterProvider.overrideWithValue(updater),
      acceptsDevNumbersProvider.overrideWithValue(config.devUsers.isNotEmpty),
    ],
  );

  // Refresh token rejected (15 days unused, revoked, user disabled), or HR blocked the phone.
  final session = SessionActions.of(container);
  api.onSessionExpired = () {
    AppRouter.router.go('/login');
    unawaited(session.endSession());
  };
  api.onDeviceInactive = (message) {
    AppRouter.router.go(Uri(path: '/login', queryParameters: {'notice': message}).toString());
    unawaited(session.endSession());
  };
  api.onUpdateRequired = () => AppRouter.updateRequired.value = true;

  final isLoggedIn = await (demoAuth ?? server.auth).isLoggedIn;
  if (isLoggedIn) AppRouter.router.go('/home');
  // The review demo never talks to the server.
  final isOnServer = !(demoAuth?.isActive.value ?? false);
  // Checked before pushes start, so an outdated app does nothing else first.
  if (isOnServer && updater != null && await isUpdateRequired(updater)) {
    AppRouter.updateRequired.value = true;
  } else if (isOnServer && isLoggedIn) {
    unawaited(server.push.start());
  }
  return container;
}

/// Asked before the first screen, so an old app is stopped even before login.
/// Offline or slow: open normally; the server still refuses old versions later.
Future<bool> isUpdateRequired(AppUpdater updater) async {
  try {
    final release = await updater.fetchStatus().timeout(const Duration(seconds: 5));
    if (release.updateRequired) updater.keepForUpdateScreen(release);
    return release.updateRequired;
  } catch (e) {
    debugPrint('Could not check the app version: $e');
    return false;
  }
}
