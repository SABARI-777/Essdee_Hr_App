import 'package:essdee_hr/models/models.dart';
import 'package:essdee_hr/widgets/widgets.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _options = ['Casual Leave', 'Sick Leave', 'Unpaid Leave', 'Privilege Leave'];

Widget _field({String? value, ValueChanged<String>? onChanged}) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: DropdownField(label: 'Leave Type', options: _options, value: value, onChanged: onChanged),
          ),
        ),
      ),
    );

/// Presses and holds the field until the picker is open; the finger stays down.
Future<TestGesture> _pressAndHold(WidgetTester tester) async {
  final gesture = await tester.startGesture(tester.getCenter(find.byType(DropdownBox)));
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
  return gesture;
}

void main() {
  testWidgets('press and hold opens the wheel with the current value in a band on the field', (tester) async {
    await tester.pumpWidget(_field(value: 'Sick Leave', onChanged: (_) {}));
    final field = tester.getRect(find.byType(DropdownBox));

    final gesture = await _pressAndHold(tester);

    expect(find.byType(BackdropFilter), findsOneWidget); // page behind is blurred
    expect(tester.getRect(find.byType(DropdownBox)), field); // the page did not move
    final band = tester.getRect(find.byType(DirectSelectBand));
    expect(band.center.dy, closeTo(field.center.dy, 1));
    expect(tester.getRect(find.text('Sick Leave').last).center.dy, closeTo(band.center.dy, 2));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('sliding down moves later options into the band; lifting the finger picks', (tester) async {
    String? picked;
    await tester.pumpWidget(_field(value: 'Casual Leave', onChanged: (v) => picked = v));

    final gesture = await _pressAndHold(tester);
    final rowHeight = tester.getRect(find.byType(DirectSelectBand)).height;
    await gesture.moveBy(Offset(0, rowHeight * 2));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(picked, 'Unpaid Leave');
    expect(find.byType(DirectSelectWheel), findsNothing);
  });

  testWidgets('lifting without sliding keeps the current value', (tester) async {
    String? picked;
    await tester.pumpWidget(_field(value: 'Sick Leave', onChanged: (v) => picked = v));

    final gesture = await _pressAndHold(tester);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(picked, 'Sick Leave');
  });

  testWidgets('a plain tap does not open it and explains how to choose', (tester) async {
    await tester.pumpWidget(_field(onChanged: (_) {}));

    await tester.tap(find.byType(DropdownBox));
    await tester.pumpAndSettle();

    expect(find.byType(DirectSelectWheel), findsNothing);
    expect(find.text('Press and hold to choose'), findsOneWidget);
  });

  testWidgets('a locked field does not open', (tester) async {
    await tester.pumpWidget(_field(value: 'Casual Leave'));
    final gesture = await _pressAndHold(tester);
    expect(find.byType(DirectSelectWheel), findsNothing);
    await gesture.up();
  });

  test('goal status codes show as words', () {
    expect(const GoalAchievement(goal: 'g', status: 'A').statusLabel, 'Achieved');
    expect(const GoalAchievement(goal: 'g', status: 'P').statusLabel, 'Partial');
    expect(const GoalAchievement(goal: 'g', status: 'N').statusLabel, 'Not Achieved');
    expect(const GoalAchievement(goal: 'g').statusLabel, '');
  });
}
