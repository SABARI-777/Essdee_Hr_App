import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/routes/app_router.dart';
import 'data/api/api_client.dart';
import 'data/auth_repository.dart';
import 'data/frappe/frappe_hr_repository.dart';
import 'data/hr_repository.dart';
import 'data/hr_storage.dart';
import 'providers/hr_providers.dart';

/// Backend address, given at build/run time:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8002 \
///               --dart-define=SITE_NAME=essdeehr.local
/// or all values from a file:  flutter run --dart-define-from-file=dev_config.json
/// Empty API_BASE_URL -> the app runs on sample data (no server needed).
/// DEV_USERS ("00000=key:secret;00001=...", development only) -> mobile
/// 00000..00009 + OTP 0000 logs in as that User with its API token.
const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
const siteName = String.fromEnvironment('SITE_NAME');
const devUsers = String.fromEnvironment('DEV_USERS');

Future<void> main() async {
  // Needed before using plugins (shared_preferences) ahead of runApp.
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await SharedPrefsStorage.open();

  final HrRepository repository;
  final AuthRepository auth;
  ApiClient? api;
  if (apiBaseUrl.isEmpty) {
    repository = HrRepository(storage: storage);
    auth = const AuthRepository();
  } else {
    api = await ApiClient.create(baseUrl: apiBaseUrl, siteName: siteName);
    // Refresh token rejected (30 days unused, revoked, user disabled).
    api.onSessionExpired = () => AppRouter.router.go('/login');
    repository = FrappeHrRepository(api, storage: storage);
    auth = FrappeAuthRepository(api, devUsers: FrappeAuthRepository.parseDevUsers(devUsers));
    // Saved tokens still valid -> skip the login screen.
    if (await auth.isLoggedIn) AppRouter.router.go('/home');
  }

  // ProviderScope stores the state of all Riverpod providers.
  // The overrides choose sample or real backend for the whole app.
  runApp(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        hrRepositoryProvider.overrideWithValue(repository),
        authRepositoryProvider.overrideWithValue(auth),
        if (api != null) isOfflineProvider.overrideWithValue(api.isOffline),
      ],
      child: const MyApp(),
    ),
  );
}
