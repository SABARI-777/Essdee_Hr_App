import 'package:essdee_hr/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpWithInsets(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(800, 400); // landscape
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(left: 40, right: 40, bottom: 24); // notch and nav bar
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: child));
  }

  testWidgets('a sub page keeps its content clear of the notch and the navigation bar', (tester) async {
    await pumpWithInsets(
      tester,
      const SubPageScaffold(title: 'Profile', body: Align(alignment: Alignment.bottomLeft, child: Text('Log Out'))),
    );

    final rect = tester.getRect(find.text('Log Out'));
    expect(rect.left, greaterThanOrEqualTo(40));
    expect(rect.bottom, lessThanOrEqualTo(400 - 24));
  });

  testWidgets('the floating tab bar keeps a gap above the navigation bar', (tester) async {
    await pumpWithInsets(
      tester,
      Scaffold(
        bottomNavigationBar: FloatingNavBar(
          items: const [
            FloatingNavItem(icon: Icons.home_outlined, selectedIcon: Icons.home, label: 'Home'),
            FloatingNavItem(icon: Icons.list_alt, selectedIcon: Icons.list_alt, label: 'Requests'),
          ],
          selectedIndex: 0,
          onSelected: (_) {},
        ),
      ),
    );

    final bar = tester.getRect(find.byType(DecoratedBox).first);
    expect(bar.bottom, lessThanOrEqualTo(400 - 24 - 10));
  });
}
