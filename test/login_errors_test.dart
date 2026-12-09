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
}
