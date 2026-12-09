import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/constants/app_config.dart';
import 'package:essdee_hr/router/app_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('AppConfig.validate', () {
    test('prod without a server address refuses to start', () {
      const config = AppConfig(flavor: AppFlavor.prod);
      expect(config.validate, throwsA(isA<StateError>()));
    });

    test('prod with development logins refuses to start', () {
      const config = AppConfig(
          flavor: AppFlavor.prod, apiBaseUrl: 'https://hr.example.com', devUsers: '00000=k:s');
      expect(config.validate, throwsA(isA<StateError>()));
    });

    test('prod with an http:// server address refuses to start', () {
      const config = AppConfig(flavor: AppFlavor.prod, apiBaseUrl: 'http://hr.example.com');
      expect(config.validate, throwsA(isA<StateError>()));
    });

    test('prod with a server address starts', () {
      const config = AppConfig(flavor: AppFlavor.prod, apiBaseUrl: 'https://hr.example.com');
      config.validate();
      expect(config.usesSampleData, isFalse);
      expect(config.isStaging, isFalse);
    });

    test('staging may use sample data and development logins', () {
      const config = AppConfig(flavor: AppFlavor.staging, devUsers: '00000=k:s');
      config.validate();
      expect(config.usesSampleData, isTrue);
      expect(config.isStaging, isTrue);
    });

    test('a build without a flavor (tests, plain flutter run) counts as staging', () {
      expect(AppConfig.fromEnvironment().flavor, AppFlavor.staging);
    });

    test('iOS, web and desktop take the flavor from APP_FLAVOR in the config file', () {
      expect(AppConfig.resolveFlavor(native: null, configured: 'prod'), AppFlavor.prod);
      expect(AppConfig.resolveFlavor(native: 'prod', configured: ''), AppFlavor.prod);
      expect(AppConfig.resolveFlavor(native: 'staging', configured: 'staging'), AppFlavor.staging);
    });

    test('a mismatched or unknown flavor refuses to start', () {
      expect(() => AppConfig.resolveFlavor(native: 'staging', configured: 'prod'), throwsStateError);
      expect(() => AppConfig.resolveFlavor(native: null, configured: 'production'), throwsStateError);
    });
  });

  group('staging banner', () {
    Future<void> pumpApp(WidgetTester tester, {required bool staging}) async {
      await tester.pumpWidget(ProviderScope(child: MyApp(showStagingBanner: staging)));
      AppRouter.router.go('/login');
      await tester.pumpAndSettle();
    }

    testWidgets('shown on staging builds', (tester) async {
      await pumpApp(tester, staging: true);
      expect(find.byWidgetPredicate((w) => w is Banner && w.message == 'STAGING'), findsOneWidget);
    });

    testWidgets('hidden on prod builds', (tester) async {
      await pumpApp(tester, staging: false);
      expect(find.byWidgetPredicate((w) => w is Banner && w.message == 'STAGING'), findsNothing);
    });
  });
}
