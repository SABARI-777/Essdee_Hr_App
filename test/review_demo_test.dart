import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/models/employee.dart';
import 'package:essdee_hr/providers/core/review_demo_overrides.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/router/app_router.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _ServerAuth implements AuthService {
  final calls = <String>[];

  @override
  Future<void> sendOtp(String mobileNo) async => calls.add('send $mobileNo');

  @override
  Future<void> verifyOtp(String mobileNo, String otp) async => calls.add('verify $mobileNo $otp');

  @override
  Future<bool> get isLoggedIn async => false;

  @override
  Future<void> logout() async => calls.add('logout');
}

class _UnreachableEmployeeService extends SampleEmployeeService {
  _UnreachableEmployeeService() : super(SampleData());

  @override
  Future<Employee> fetchCurrentEmployee() async =>
      throw const ApiException('No internet', kind: ApiErrorKind.noInternet);
}

void main() {
  const demoMobile = ReviewDemoAuthService.mobileNo;
  const demoOtp = ReviewDemoAuthService.otp;
  late _ServerAuth server;
  late MemoryStorage storage;
  late ReviewDemoAuthService auth;

  setUp(() {
    server = _ServerAuth();
    storage = MemoryStorage();
    auth = ReviewDemoAuthService(server, storage);
  });

  group('ReviewDemoAuthService', () {
    test('demo login never calls the server and stays on after a restart', () async {
      await auth.sendOtp(demoMobile);
      await auth.verifyOtp(demoMobile, demoOtp);

      expect(server.calls, isEmpty);
      expect(auth.isActive.value, isTrue);
      expect(await auth.isLoggedIn, isTrue);
      expect(ReviewDemoAuthService(server, storage).isActive.value, isTrue);
    });

    test('wrong demo OTP is rejected', () async {
      await auth.sendOtp(demoMobile);
      expect(() => auth.verifyOtp(demoMobile, '0000'), throwsA(isA<ApiException>()));
      expect(auth.isActive.value, isFalse);
    });

    test('logout leaves demo mode without calling the server', () async {
      await auth.verifyOtp(demoMobile, demoOtp);
      await auth.logout();

      expect(server.calls, isEmpty);
      expect(auth.isActive.value, isFalse);
      expect(ReviewDemoAuthService(server, storage).isActive.value, isFalse);
    });

    test('other numbers use the server login', () async {
      await auth.sendOtp('9876543210');
      await auth.verifyOtp('9876543210', '4321');
      await auth.logout();

      expect(server.calls, ['send 9876543210', 'verify 9876543210 4321', 'logout']);
      expect(auth.isActive.value, isFalse);
    });
  });

  test('demo login switches the app to sample data and back', () async {
    final serverServices = AppServices.sample();
    final demoServices = AppServices.sample();
    final container = ProviderContainer(
      overrides: serverOverrides(
        auth: auth,
        server: serverServices,
        demo: demoServices,
        isServerOffline: ValueNotifier(true),
      ),
    );
    addTearDown(container.dispose);

    expect(container.read(employeeServiceProvider), same(serverServices.employee));
    expect(container.read(authServiceProvider), same(auth));
    expect(container.read(isOfflineProvider).value, isTrue);

    await container.read(authServiceProvider).verifyOtp(demoMobile, demoOtp);
    expect(container.read(employeeServiceProvider), same(demoServices.employee));
    expect(container.read(authServiceProvider), same(auth));
    expect(container.read(isOfflineProvider).value, isFalse);

    await container.read(authServiceProvider).logout();
    expect(container.read(employeeServiceProvider), same(serverServices.employee));
  });

  testWidgets('demo login through the login screens shows sample data with the server unreachable',
      (tester) async {
    final unreachable = AppServices.sample();
    AppRouter.router.go('/login');
    await tester.pumpWidget(ProviderScope(
      overrides: serverOverrides(
        auth: auth,
        server: AppServices(
          auth: unreachable.auth,
          employee: _UnreachableEmployeeService(),
          requests: unreachable.requests,
          attendance: unreachable.attendance,
          evaluation: unreachable.evaluation,
          notifications: unreachable.notifications,
        ),
        demo: AppServices.sample(),
        isServerOffline: ValueNotifier(true),
      ),
      child: const MyApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('No connection'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), demoMobile);
    await tester.tap(find.text('Send OTP'));
    await tester.pumpAndSettle();
    for (var i = 0; i < demoOtp.length; i++) {
      await tester.enterText(find.byType(TextField).at(i), demoOtp[i]);
      await tester.pump();
    }
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.textContaining('SABARI'), findsWidgets);
    expect(find.textContaining('No connection'), findsNothing);
  });
}
