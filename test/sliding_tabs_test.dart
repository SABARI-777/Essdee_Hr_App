import 'package:essdee_hr/screens/shell/sliding_branch_container.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> show(WidgetTester tester, int index) => tester.pumpWidget(MaterialApp(
        home: SlidingBranchContainer(
          currentIndex: index,
          children: const [Text('Home page'), Text('Requests page'), Text('Team page')],
        ),
      ));

  double leftOf(WidgetTester tester, String text) => tester.getTopLeft(find.text(text)).dx;

  testWidgets('a tap mid-slide moves the pages on from where they are', (tester) async {
    await show(tester, 0);
    await show(tester, 1);
    await tester.pump(const Duration(milliseconds: 100));
    final requestsMidway = leftOf(tester, 'Requests page');
    expect(requestsMidway, greaterThan(0)); // still coming in from the right

    await show(tester, 2); // the first frame of the new slide
    // It leaves from where it was, not from the centre.
    expect(leftOf(tester, 'Requests page'), closeTo(requestsMidway, 1));

    await tester.pumpAndSettle();
    expect(leftOf(tester, 'Team page'), 0);
    expect(find.text('Requests page'), findsNothing); // offstage once done
  });

  testWidgets('going back mid-slide reverses the page that was coming in', (tester) async {
    await show(tester, 0);
    await show(tester, 1);
    await tester.pump(const Duration(milliseconds: 100));
    final homeMidway = leftOf(tester, 'Home page');
    expect(homeMidway, lessThan(0));

    await show(tester, 0);
    expect(leftOf(tester, 'Home page'), closeTo(homeMidway, 1));
    await tester.pumpAndSettle();
    expect(leftOf(tester, 'Home page'), 0);
  });

  testWidgets('each page is drawn behind its own repaint boundary', (tester) async {
    await show(tester, 0);
    expect(
      find.ancestor(of: find.text('Home page'), matching: find.byType(RepaintBoundary)),
      findsWidgets,
    );
    expect(
      tester.widget<RepaintBoundary>(find.ancestor(of: find.text('Home page'), matching: find.byType(RepaintBoundary)).first).child,
      isA<Text>(),
    );
  });
}
