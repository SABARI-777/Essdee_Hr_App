import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/router/app_router.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/screens/login/login_screen.dart';
import 'package:essdee_hr/screens/update/update_screen.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'frappe_repository_test.dart' show FakeFrappe, message;

const phone = AppDevice(
  deviceId: 'abc123',
  platform: 'Android',
  appVersion: '1.0.0',
  info: {'device_model': 'RMX5101', 'os_version': 'Android 14'},
);

const userPath = 'GET /api/method/frappe.auth.get_logged_user';

Future<(ApiClient, MemoryTokenStore)> loggedIn(FakeFrappe fake) async {
  final store = MemoryTokenStore()..tokens = const AuthTokens(accessToken: 'A1', refreshToken: 'R1');
  final api = ApiClient(Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = fake,
      tokenStore: store, device: phone);
  await api.loadTokens();
  return (api, store);
}

Map<String, Object?> inactive() => {
      'exc_type': 'DeviceInactiveError',
      '_server_messages': jsonEncode([jsonEncode({'message': 'This phone was logged out by HR.'})]),
    };

class FakeUpdater extends AppUpdater {
  final AppRelease release;
  int updates = 0;
  int fetches = 0;
  Object? error;

  FakeUpdater(this.release) : super(ApiClient(Dio()), phone);

  @override
  Future<AppRelease> fetchStatus() async {
    fetches++;
    if (error case final e?) throw e;
    return release;
  }

  @override
  Future<void> update(AppRelease release) async => updates++;
}

const statusPath = 'GET /api/method/essdee_attendance.mobile_device.get_app_status';

class FakePlay extends PlayUpdates {
  final UpdateAvailability availability;
  final AppUpdateResult result;
  final bool fails;
  int starts = 0;

  FakePlay(this.availability, {this.result = AppUpdateResult.success, this.fails = false});

  @override
  Future<AppUpdateInfo> checkForUpdate() async {
    if (fails) throw StateError('Play services missing');
    return AppUpdateInfo(
      updateAvailability: availability,
      immediateUpdateAllowed: true,
      immediateAllowedPreconditions: null,
      flexibleUpdateAllowed: false,
      flexibleAllowedPreconditions: null,
      availableVersionCode: 2,
      installStatus: InstallStatus.unknown,
      packageName: 'com.essdee.hr',
      clientVersionStalenessDays: null,
      updatePriority: 0,
    );
  }

  @override
  Future<AppUpdateResult> performImmediateUpdate() async {
    starts++;
    return result;
  }
}

/// Secure storage that fails like a broken Android Keystore.
class BrokenSecureStorage extends FlutterSecureStorage {
  bool wiped = false;

  @override
  Future<String?> read({required String key, AppleOptions? iOptions, AndroidOptions? aOptions,
      LinuxOptions? lOptions, WebOptions? webOptions, AppleOptions? mOptions, WindowsOptions? wOptions}) async =>
      throw Exception('BadPaddingException');

  @override
  Future<void> deleteAll({AppleOptions? iOptions, AndroidOptions? aOptions, LinuxOptions? lOptions,
      WebOptions? webOptions, AppleOptions? mOptions, WindowsOptions? wOptions}) async => wiped = true;
}

void main() {
  group('device headers', () {
    test('every request says which phone and app version sent it', () async {
      final fake = FakeFrappe({userPath: (_) => message('emp@essdee.fit')});
      final (api, _) = await loggedIn(fake);

      await api.get('frappe.auth.get_logged_user');

      final headers = fake.calls.single.headers;
      expect(headers['X-Device-Id'], 'abc123');
      expect(headers['X-App-Version'], '1.0.0');
      expect(headers.containsKey('X-App-Platform'), isFalse);
    });

    test('the browser sends no device headers', () async {
      final fake = FakeFrappe({userPath: (_) => message('emp@essdee.fit')});
      final api = ApiClient(Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = fake);

      await api.get('frappe.auth.get_logged_user');

      expect(fake.calls.single.headers.containsKey('X-Device-Id'), isFalse);
    });

    test('login sends the device details for the login log', () async {
      final fake = FakeFrappe({
        'POST /api/method/essdee_attendance.api.send_otp': (_) => message({'status': 200, 'attempt_id': 'ATT-1'}),
        'POST /api/method/essdee_attendance.api.verify_otp': (_) =>
            message({'status': 200, 'access_token': 'A1', 'refresh_token': 'R1'}),
      });
      final api = ApiClient(Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = fake, device: phone);
      final auth = FrappeAuthService(api);

      await auth.sendOtp('9876543210');
      await auth.verifyOtp('9876543210', '1234');

      final sent = fake.calls.last.data as Map<String, dynamic>;
      expect(jsonDecode(sent['device_info'] as String), {'device_model': 'RMX5101', 'os_version': 'Android 14'});
    });
  });

  group('server refusals', () {
    test('an outdated app is sent to the update screen', () async {
      var updateAsked = false;
      final fake = FakeFrappe({userPath: (_) => (426, {'exc_type': 'AppUpdateRequiredError'})});
      final (api, store) = await loggedIn(fake);
      api.onUpdateRequired = () => updateAsked = true;

      await expectLater(api.get('frappe.auth.get_logged_user'),
          throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.updateRequired)));
      expect(updateAsked, isTrue);
      expect(store.tokens, isNotNull); // still logged in after the update
    });

    test('a 401 logout from the server logs the phone out once, with the reason', () async {
      final notices = <String>[];
      var expired = false;
      final fake = FakeFrappe({
        userPath: (_) => (401, inactive()),
        'POST /api/method/${ApiClient.refreshMethod}': (_) => (401, inactive()),
      });
      final (api, store) = await loggedIn(fake);
      api.onDeviceInactive = notices.add;
      api.onSessionExpired = () => expired = true;

      await expectLater(api.get('frappe.auth.get_logged_user'),
          throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.deviceInactive)));
      expect(notices, ['This phone was logged out by HR.']);
      expect(expired, isFalse);
      expect(store.tokens, isNull);
    });

    test('403 only means not allowed: the phone stays logged in', () async {
      final fake = FakeFrappe({userPath: (_) => (403, {'exc_type': 'PermissionError'})});
      final (api, store) = await loggedIn(fake);

      await expectLater(api.get('frappe.auth.get_logged_user'),
          throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.permission)));
      expect(store.tokens, isNotNull);
    });

    test('a refused token refresh on an inactive device also says why', () async {
      String? notice;
      final fake = FakeFrappe({
        userPath: (_) => (401, {'exc_type': 'AuthenticationError'}),
        'POST /api/method/${ApiClient.refreshMethod}': (_) => (401, inactive()),
      });
      final (api, store) = await loggedIn(fake);
      api.onDeviceInactive = (message) => notice = message;

      await expectLater(api.get('frappe.auth.get_logged_user'), throwsA(isA<ApiException>()));
      expect(notice, 'This phone was logged out by HR.');
      expect(store.tokens, isNull);
    });
  });

  group('updater', () {
    test('the version check sends no token and reads 1 as required', () async {
      final fake = FakeFrappe({statusPath: (_) => message({'update_required': 1, 'app_version': '1.3.0'})});
      final (api, _) = await loggedIn(fake);

      final release = await AppUpdater(api, phone).fetchStatus();

      expect(release.updateRequired, isTrue);
      expect(release.appVersion, '1.3.0');
      expect(fake.calls.single.headers.containsKey('Authorization'), isFalse);
    });

    test('only https Play Store and App Store links may open', () {
      expect(AppUpdater.storeUri(' https://play.google.com/store/apps/details?id=x '), isNotNull);
      expect(AppUpdater.storeUri('https://apps.apple.com/app/id1'), isNotNull);
      expect(AppUpdater.storeUri('http://play.google.com/store'), isNull);
      expect(AppUpdater.storeUri('https://evil.example.com/app.apk'), isNull);
      expect(AppUpdater.storeUri('intent://play.google.com'), isNull);
      expect(AppUpdater.storeUri(null), isNull);
    });

    test("a Play link must be this app's own page, so staging never opens the production app", () {
      const prod = 'https://play.google.com/store/apps/details?id=com.essdeegroups.hr';
      expect(AppUpdater.storeUri(prod, packageName: 'com.essdeegroups.hr'), isNotNull);
      expect(AppUpdater.storeUri(prod, packageName: 'com.essdeegroups.hr.staging'), isNull);
      expect(AppUpdater.storeUri('https://apps.apple.com/app/id1', packageName: 'com.essdeegroups.hr.staging'),
          isNotNull); // App Store links have no package id
    });

    test('the staging app says to install the new build instead of opening the store', () async {
      const staging = AppDevice(
          deviceId: 'abc123', platform: 'iOS', appVersion: '1.0.0', packageName: 'com.essdeegroups.hr.staging');
      final updater = AppUpdater(ApiClient(Dio()), staging);
      await expectLater(
        updater.update(const AppRelease(
            updateRequired: true, storeLink: 'https://play.google.com/store/apps/details?id=com.essdeegroups.hr')),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('install the new build'))),
      );
    });

    test('Play update: installed, resumed, cancelled, or unavailable', () async {
      final api = ApiClient(Dio());
      Future<PlayUpdateOutcome> outcome(FakePlay play) => AppUpdater(api, phone, play: play).installFromPlay();

      expect(await outcome(FakePlay(UpdateAvailability.updateAvailable)), PlayUpdateOutcome.installed);
      expect(await outcome(FakePlay(UpdateAvailability.developerTriggeredUpdateInProgress)),
          PlayUpdateOutcome.installed);
      expect(await outcome(FakePlay(UpdateAvailability.updateAvailable, result: AppUpdateResult.userDeniedUpdate)),
          PlayUpdateOutcome.cancelled);
      expect(await outcome(FakePlay(UpdateAvailability.updateNotAvailable)), PlayUpdateOutcome.unavailable);
      expect(await outcome(FakePlay(UpdateAvailability.updateAvailable, fails: true)),
          PlayUpdateOutcome.unavailable);
    });

    test('cancelling the Play update does not open the store instead', () async {
      final play = FakePlay(UpdateAvailability.updateAvailable, result: AppUpdateResult.userDeniedUpdate);
      final updater = AppUpdater(ApiClient(Dio()), phone, play: play);

      await expectLater(updater.update(const AppRelease(updateRequired: true, storeLink: 'https://play.google.com/x')),
          throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('cancelled'))));
    });

    test('an outdated app whose token expired is sent to update, not to login', () async {
      var updateAsked = false;
      var expired = false;
      final fake = FakeFrappe({
        userPath: (_) => (401, {'exc_type': 'AuthenticationError'}),
        'POST /api/method/${ApiClient.refreshMethod}': (_) => (426, {'exc_type': 'AppUpdateRequiredError'}),
      });
      final (api, store) = await loggedIn(fake);
      api.onUpdateRequired = () => updateAsked = true;
      api.onSessionExpired = () => expired = true;

      await expectLater(api.get('frappe.auth.get_logged_user'), throwsA(isA<ApiException>()));
      expect(updateAsked, isTrue);
      expect(expired, isFalse);
      expect(store.tokens, isNotNull);
    });

    test('an inactive device is logged out without trying a token refresh', () async {
      final fake = FakeFrappe({userPath: (_) => (401, inactive())});
      final (api, _) = await loggedIn(fake);
      String? notice;
      api.onDeviceInactive = (message) => notice = message;

      await expectLater(api.get('frappe.auth.get_logged_user'), throwsA(isA<ApiException>()));
      expect(notice, 'This phone was logged out by HR.');
      expect(fake.calls.where((c) => c.path.contains(ApiClient.refreshMethod)), isEmpty);
    });

    test('a saved login is read back after a restart, and logout removes it', () async {
      FlutterSecureStorage.setMockInitialValues({});
      const tokens = AuthTokens(accessToken: 'access-1', refreshToken: 'refresh-1');

      await const SecureTokenStore().write(tokens);
      final restarted = await const SecureTokenStore().read(); // a new store, as after a restart
      expect(restarted?.accessToken, 'access-1');
      expect(restarted?.refreshToken, 'refresh-1');

      await const SecureTokenStore().write(null);
      expect(await const SecureTokenStore().read(), isNull);
    });

    test('half a saved login (no refresh token) counts as logged out', () async {
      FlutterSecureStorage.setMockInitialValues({'access_token': 'access-1'});
      expect(await const SecureTokenStore().read(), isNull);
    });

    test('unreadable secure storage logs out instead of freezing startup', () async {
      final storage = BrokenSecureStorage();

      expect(await SecureTokenStore(storage).read(), isNull);
      expect(storage.wiped, isTrue);
    });
  });

  group('screens', () {
    testWidgets('update screen shows both versions and starts the update', (tester) async {
      final updater = FakeUpdater(const AppRelease(
          updateRequired: true, appVersion: '1.3.0', message: 'New attendance features.'));
      await tester.pumpWidget(ProviderScope(
        overrides: [appUpdaterProvider.overrideWithValue(updater)],
        child: const MaterialApp(home: UpdateScreen()),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Update required'), findsOneWidget);
      expect(find.text('New attendance features.'), findsOneWidget);
      expect(find.textContaining('Your version: 1.0.0'), findsOneWidget);
      expect(find.textContaining('New version: 1.3.0'), findsOneWidget);

      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();
      expect(updater.updates, 1);
    });

    testWidgets('a required update keeps every route on /update until it is lifted', (tester) async {
      final updater = FakeUpdater(const AppRelease(updateRequired: true, appVersion: '1.3.0'));
      await tester.pumpWidget(ProviderScope(
        overrides: [appUpdaterProvider.overrideWithValue(updater)],
        child: const MyApp(),
      ));
      AppRouter.router.go('/login');
      await tester.pumpAndSettle();

      AppRouter.updateRequired.value = true;
      await tester.pumpAndSettle();
      expect(find.text('Update required'), findsOneWidget);

      AppRouter.router.go('/home'); // a deep link or browser URL
      await tester.pumpAndSettle();
      expect(AppRouter.router.state.matchedLocation, '/update');

      AppRouter.updateRequired.value = false;
      await tester.pumpAndSettle();
      expect(AppRouter.router.state.matchedLocation, '/login');
    });

    testWidgets('the update screen lets the app go on when HR no longer requires the update', (tester) async {
      final updater = FakeUpdater(const AppRelease(updateRequired: false));
      await tester.pumpWidget(ProviderScope(
        overrides: [appUpdaterProvider.overrideWithValue(updater)],
        child: const MyApp(),
      ));
      AppRouter.updateRequired.value = true;
      await tester.pumpAndSettle();

      expect(AppRouter.updateRequired.value, isFalse);
      expect(AppRouter.router.state.matchedLocation, '/login');
    });

    testWidgets("the update screen uses the startup check's answer instead of asking again", (tester) async {
      final updater = FakeUpdater(const AppRelease(updateRequired: true, appVersion: '9.9.9'))
        ..keepForUpdateScreen(const AppRelease(updateRequired: true, appVersion: '1.3.0'));
      await tester.pumpWidget(ProviderScope(
        overrides: [appUpdaterProvider.overrideWithValue(updater)],
        child: const MaterialApp(home: UpdateScreen()),
      ));
      await tester.pumpAndSettle();

      expect(find.textContaining('New version: 1.3.0'), findsOneWidget);
      expect(updater.fetches, 0);
    });

    testWidgets('a failed update check says why and offers Try again', (tester) async {
      final updater = FakeUpdater(const AppRelease(updateRequired: true, appVersion: '1.3.0'))
        ..error = const ApiException('No internet connection.', kind: ApiErrorKind.noInternet);
      await tester.pumpWidget(ProviderScope(
        retry: noProviderRetry, // as in main.dart
        overrides: [appUpdaterProvider.overrideWithValue(updater)],
        child: const MaterialApp(home: UpdateScreen()),
      ));
      await tester.pumpAndSettle();
      expect(find.text('No internet connection.'), findsOneWidget);

      updater.error = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.textContaining('New version: 1.3.0'), findsOneWidget);
      expect(updater.fetches, 2);
    });

    testWidgets('login screen explains why the device was logged out', (tester) async {
      await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(home: EssdeeLoginScreen(notice: 'This phone was logged out by HR.')),
      ));
      await tester.pumpAndSettle();

      expect(find.text('This phone was logged out by HR.'), findsOneWidget);
    });
  });
}
