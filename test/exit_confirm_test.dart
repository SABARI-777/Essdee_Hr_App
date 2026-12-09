import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/router/app_router.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> platformCalls;

  setUp(() {
    platformCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        platformCalls.add(call.method);
        return null;
      },
    );
  });

  Future<void> openApp(WidgetTester tester, String location) async {
    AppRouter.router.go(location);
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    await tester.pump(const Duration(seconds: 2));
  }

  Future<void> pressBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('Back on Home asks first, and Stay keeps the app open', (tester) async {
    await openApp(tester, '/home');

    await pressBack(tester);
    expect(find.text('Exit Essdee HR?'), findsOneWidget);

    await tester.tap(find.text('Stay'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Exit Essdee HR?'), findsNothing);
    expect(platformCalls, isNot(contains('SystemNavigator.pop')));
    expect(AppRouter.router.state.matchedLocation, '/home');
  });

  testWidgets('Exit closes the app', (tester) async {
    await openApp(tester, '/home');

    await pressBack(tester);
    await tester.tap(find.text('Exit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(platformCalls, contains('SystemNavigator.pop'));
  });
}
