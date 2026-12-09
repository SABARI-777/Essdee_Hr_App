import 'package:essdee_hr/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the time picker opens in the middle of the screen and returns the time', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? picked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 300,
            child: TimeField(label: 'Start Time', value: '14:30', onChanged: (v) => picked = v),
          ),
        ),
      ),
    ));

    await tester.tap(find.byIcon(Icons.schedule_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
    final dialog = tester.getRect(find.byType(Dialog));
    expect(dialog.center.dy, closeTo(450, 1)); // centred vertically
    expect(find.text('Select Time'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(picked, '14:30');
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('the chosen time is highlighted at once and scrolling picks a new one', (tester) async {
    String? picked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: TimeField(label: 'Start Time', value: '09:05', onChanged: (v) => picked = v)),
    ));
    await tester.tap(find.byIcon(Icons.schedule_outlined));
    await tester.pumpAndSettle();

    final nine = tester.widget<Text>(find.text('9'));
    expect(nine.style?.fontWeight, FontWeight.w600); // no scroll needed to show the choice

    await tester.drag(find.text('9'), const Offset(0, -40)); // one hour down the wheel
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(picked, '10:05');
  });
}
