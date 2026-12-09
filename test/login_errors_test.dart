import 'dart:async';

import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/router/app_router.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Fails with something other than an ApiException, like a bad server reply.
class _BrokenAuth extends SampleAuthService {
  const _BrokenAuth();

  @override
  Future<void> sendOtp(String mobileNo) async => throw const FormatException('bad JSON');
}

/// Answers only when [reply] completes.
class _SlowAuth extends SampleAuthService {
  final reply = Completer<void>();

  @override
  Future<void> sendOtp(String mobileNo) => reply.future;
}

void main() {
  testWidgets('an unexpected send failure shows a message and frees the button', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [authServiceProvider.overrideWithValue(const _BrokenAuth())],
      child: const MyApp(),
    ));
    AppRouter.router.go('/login');
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), '9876543210');
    await tester.tap(find.text('Send OTP'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't send the OTP. Please try again."), findsOneWidget);
    expect(find.textContaining('bad JSON'), findsNothing);
    await tester.tap(find.text('Send OTP')); // still enabled
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Send OTP shows a spinner while the server answers', (tester) async {
    final auth = _SlowAuth();
    await tester.pumpWidget(ProviderScope(
      overrides: [authServiceProvider.overrideWithValue(auth)],
      child: const MyApp(),
    ));
    AppRouter.router.go('/login');
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), '9876543210');
    await tester.tap(find.text('Send OTP'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Send OTP'), findsNothing);

    auth.reply.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  for (final hasDevUsers in [false, true]) {
    testWidgets('dev number 00000 is ${hasDevUsers ? 'accepted with' : 'refused without'} DEV_USERS', (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [acceptsDevNumbersProvider.overrideWithValue(hasDevUsers)],
        child: const MyApp(),
      ));
      AppRouter.router.go('/login');
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), '00000');
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();

      expect(find.text('Please enter a valid 10-digit mobile number'), hasDevUsers ? findsNothing : findsWidgets);
    });
  }

  testWidgets('Back on the OTP screen returns to the number, not out of the app', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    AppRouter.router.go('/login');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '9876543210');
    await tester.tap(find.text('Send OTP'));
    await tester.pumpAndSettle();
    expect(AppRouter.router.state.matchedLocation, '/otp-verification');

    expect(await tester.binding.handlePopRoute(), isTrue); // handled: the app stays open
    await tester.pumpAndSettle();
    expect(AppRouter.router.state.matchedLocation, '/login');
    expect(find.text('Send OTP'), findsOneWidget);
    expect(find.textContaining('9876543210'), findsOneWidget); // number kept
  });

  testWidgets('with text at 2x the number, button and OTP boxes grow instead of clipping', (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    AppRouter.router.go('/login');
    await tester.pumpAndSettle();

    final field = tester.getSize(find.byType(TextFormField));
    final number = tester.getSize(find.byType(EditableText));
    expect(field.height, greaterThanOrEqualTo(number.height)); // the typed number is not cut off
    expect(tester.getSize(find.byType(ElevatedButton)).height, greaterThan(46));

    await tester.enterText(find.byType(TextFormField), '9876543210');
    await tester.tap(find.text('Send OTP'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final box = find.byType(TextField).first;
    expect(tester.getSize(box).height, greaterThan(46));
  });
}
