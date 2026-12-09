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

  Future<String?> pickAfterDrag(WidgetTester tester, String value, String from, double dy) async {
    String? picked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: TimeField(label: 'Start Time', value: value, onChanged: (v) => picked = v)),
    ));
    await tester.tap(find.byIcon(Icons.schedule_outlined));
    await tester.pumpAndSettle();
    await tester.drag(find.text(from).hitTestable().first, Offset(0, dy));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    return picked;
  }

  testWidgets('minutes go round like a clock: after 59 comes 00', (tester) async {
    expect(await pickAfterDrag(tester, '09:59', '59', -40), '09:00');
  });

  testWidgets('minutes go round backwards: before 00 comes 59', (tester) async {
    expect(await pickAfterDrag(tester, '09:00', '00', 40), '09:59');
  });

  testWidgets('hours go round: after 12 comes 1, before 1 comes 12', (tester) async {
    expect(await pickAfterDrag(tester, '12:30', '12', -40), '13:30'); // 12 PM -> 1 PM
    expect(await pickAfterDrag(tester, '01:15', '1', 40), '00:15'); // 1 AM -> 12 AM
  });
}
