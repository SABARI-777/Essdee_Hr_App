import 'package:essdee_hr/models/models.dart';
import 'package:essdee_hr/widgets/widgets.dart';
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

Future<void> _open(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the current value sits in a band exactly on the field, over a blurred page', (tester) async {
    await tester.pumpWidget(_field(value: 'Sick Leave', onChanged: (_) {}));
    final field = tester.getRect(find.byType(InputDecorator));

    await _open(tester, 'Sick Leave');

    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(tester.getRect(find.byType(InputDecorator)), field); // the page did not move
    final band = tester.getRect(find.byType(DirectSelectBand));
    expect(band.center.dy, closeTo(field.center.dy, 1));
    final current = tester.widget<DropdownOptionRow>(
      find.ancestor(of: find.text('Sick Leave').last, matching: find.byType(DropdownOptionRow)),
    );
    expect(current.isSelected, isTrue);
    expect(tester.getRect(find.text('Sick Leave').last).center.dy, closeTo(band.center.dy, 2));
  });

  testWidgets('tapping the band picks the current option; tapping a row below picks that one', (tester) async {
    String? picked;
    await tester.pumpWidget(_field(value: 'Sick Leave', onChanged: (v) => picked = v));

    await _open(tester, 'Sick Leave');
    await tester.tapAt(tester.getCenter(find.byType(DirectSelectBand)));
    await tester.pumpAndSettle();
    expect(picked, 'Sick Leave');
    expect(find.byType(DirectSelectWheel), findsNothing);

    await _open(tester, 'Sick Leave');
    final band = tester.getRect(find.byType(DirectSelectBand));
    await tester.tapAt(band.center + Offset(0, band.height)); // one row below
    await tester.pumpAndSettle();
    expect(picked, 'Unpaid Leave');
  });

  testWidgets('scrolling moves another option into the band', (tester) async {
    String? picked;
    await tester.pumpWidget(_field(onChanged: (v) => picked = v));

    await _open(tester, 'Select leave type');
    final band = tester.getRect(find.byType(DirectSelectBand));
    await tester.drag(find.byType(ListWheelScrollView), Offset(0, -band.height * 2));
    await tester.pumpAndSettle();
    await tester.tapAt(band.center);
    await tester.pumpAndSettle();
    expect(picked, 'Unpaid Leave');
  });

  testWidgets('tapping the blur beside the wheel closes without a change', (tester) async {
    String? picked;
    await tester.pumpWidget(_field(onChanged: (v) => picked = v));

    await _open(tester, 'Select leave type');
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byType(DirectSelectWheel), findsNothing);
    expect(picked, isNull);
  });

  testWidgets('a locked field shows its value and does not open', (tester) async {
    await tester.pumpWidget(_field(value: 'Casual Leave'));
    await _open(tester, 'Casual Leave');
    expect(find.byType(DirectSelectWheel), findsNothing);
  });

  test('goal status codes show as words', () {
    expect(const GoalAchievement(goal: 'g', status: 'A').statusLabel, 'Achieved');
    expect(const GoalAchievement(goal: 'g', status: 'P').statusLabel, 'Partial');
    expect(const GoalAchievement(goal: 'g', status: 'N').statusLabel, 'Not Achieved');
    expect(const GoalAchievement(goal: 'g').statusLabel, '');
  });
}
