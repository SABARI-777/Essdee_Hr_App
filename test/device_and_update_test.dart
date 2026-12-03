import 'dart:convert';

import 'package:dio/dio.dart';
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

  FakeUpdater(this.release) : super(ApiClient(Dio()), phone);

  @override
  Future<AppRelease> fetchStatus() async => release;

  @override
  Future<void> update(AppRelease release) async => updates++;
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

    testWidgets('login screen explains why the device was logged out', (tester) async {
      await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(home: EssdeeLoginScreen(notice: 'This phone was logged out by HR.')),
      ));
      await tester.pumpAndSettle();

      expect(find.text('This phone was logged out by HR.'), findsOneWidget);
    });
  });
}
