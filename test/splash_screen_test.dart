import 'package:essdee_hr/screens/splash/splash_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('splash shows the company logo and a loading indicator', (tester) async {
    await tester.pumpWidget(const SplashScreen());
    expect(find.image(const AssetImage('assets/images/company_logo_mark.png')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
