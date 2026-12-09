import 'package:essdee_hr/screens/splash/splash_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('splash shows the company logo and a loading indicator', (tester) async {
    await tester.pumpWidget(const SplashScreen());
    final logo = find.byWidgetPredicate((w) =>
        w is Image &&
        w.image is ResizeImage &&
        (w.image as ResizeImage).imageProvider == const AssetImage('assets/images/company_logo_mark.png'));
    expect(logo, findsOneWidget); // decoded at the size drawn
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
