import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:essdee_hr/app.dart';

void main() {
  testWidgets('ESSDEE HR login route test', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MyApp()));

    // Verify login screen is displayed
    expect(find.text('Login to Essdee HRMS'), findsOneWidget);

    // Verify Send OTP button exists
    expect(find.text('Send OTP'), findsOneWidget);
  });
}