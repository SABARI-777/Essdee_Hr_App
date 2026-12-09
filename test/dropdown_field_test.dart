import 'package:essdee_hr/models/models.dart';
import 'package:essdee_hr/screens/request_form/widgets/leave_details_card.dart';
import 'package:essdee_hr/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _options = ['Casual Leave', 'Sick Leave', 'Leave Without Pay'];

Widget _form({String? value, ValueChanged<String>? onChanged}) => MaterialApp(
      home: Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownField(
              label: 'Leave Type',
              options: _options,
              value: value,
              onChanged: onChanged,
              iconFor: leaveTypeIcon,
            ),
            const ReadOnlyField(label: 'From Date', value: '22 Oct 2026'),
          ],
        ),
      ),
    );

void main() {
  testWidgets('opens a card of option tiles right below the field, over the page', (tester) async {
    await tester.pumpWidget(_form(value: 'Casual Leave', onChanged: (_) {}));
    final field = tester.getRect(find.byType(DropdownBox));
    final nextField = tester.getRect(find.text('From Date'));

    await tester.tap(find.byType(DropdownBox));
    await tester.pumpAndSettle();

    final tiles = find.byType(DropdownOptionTile);
    expect(tiles, findsNWidgets(3));
    final card = tester.getRect(find.byType(DropdownOptionList));
    expect(card.top, greaterThanOrEqualTo(field.bottom)); // below the field
    expect(card.width, closeTo(field.width, 1)); // as wide as the field
    expect(tester.getRect(find.text('From Date')), nextField); // nothing pushed down
    expect(tester.widget<DropdownOptionTile>(tiles.first).isSelected, isTrue);
    expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);
    expect(find.byIcon(Icons.monitor_heart_outlined), findsOneWidget); // Sick Leave icon
  });

  testWidgets('tapping a tile picks it and closes the card', (tester) async {
    String? picked;
    await tester.pumpWidget(_form(onChanged: (v) => picked = v));

    await tester.tap(find.text('Select leave type'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sick Leave'));
    await tester.pumpAndSettle();

    expect(picked, 'Sick Leave');
    expect(find.byType(DropdownOptionList), findsNothing);
  });

  testWidgets('tapping outside closes the card without a change', (tester) async {
    String? picked;
    await tester.pumpWidget(_form(onChanged: (v) => picked = v));

    await tester.tap(find.text('Select leave type'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 590));
    await tester.pumpAndSettle();

    expect(find.byType(DropdownOptionList), findsNothing);
    expect(picked, isNull);
  });

  testWidgets('a locked field shows its value and does not open', (tester) async {
    await tester.pumpWidget(_form(value: 'Casual Leave'));
    await tester.tap(find.byType(DropdownBox));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownOptionList), findsNothing);
  });

  test('leave types get matching icons', () {
    expect(leaveTypeIcon('Casual Leave'), Icons.wb_sunny_outlined);
    expect(leaveTypeIcon('Sick Leave'), Icons.monitor_heart_outlined);
    expect(leaveTypeIcon('Leave Without Pay'), Icons.account_balance_wallet_outlined);
    expect(leaveTypeIcon('Privilege Leave'), Icons.event_available_outlined);
    expect(leaveTypeIcon('Marriage Leave'), Icons.event_note_outlined);
  });

  test('goal status codes show as words', () {
    expect(const GoalAchievement(goal: 'g', status: 'A').statusLabel, 'Achieved');
    expect(const GoalAchievement(goal: 'g', status: 'P').statusLabel, 'Partial');
    expect(const GoalAchievement(goal: 'g', status: 'N').statusLabel, 'Not Achieved');
    expect(const GoalAchievement(goal: 'g').statusLabel, '');
  });

  testWidgets('opens above the field when the keyboard leaves no room below', (tester) async {
    tester.view.physicalSize = const Size(400, 700);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300); // keyboard
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        resizeToAvoidBottomInset: false,
        body: ListView(
          children: [
            const SizedBox(height: 300),
            DropdownField(label: 'Leave Type', options: _options, value: null, onChanged: (_) {}),
          ],
        ),
      ),
    ));

    await tester.tap(find.byType(DropdownBox));
    await tester.pumpAndSettle();

    final field = tester.getRect(find.byType(DropdownBox));
    final card = tester.getRect(find.byType(DropdownOptionList));
    expect(card.bottom, lessThanOrEqualTo(field.top));
    expect(card.top, greaterThanOrEqualTo(0));
  });

  testWidgets('a short list near the page bottom still opens below, off the field above', (tester) async {
    // The approver field on a request form that fits the screen, so it cannot scroll up.
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(
          children: [
            const SizedBox(height: 480, child: Text('Purpose')),
            DropdownField(label: 'Approver', options: const ['JOHN', 'MAX', 'PRIYA'], value: 'JOHN', onChanged: (_) {}),
          ],
        ),
      ),
    ));
    final purpose = tester.getRect(find.text('Purpose'));

    await tester.tap(find.byType(DropdownBox));
    await tester.pumpAndSettle();

    final field = tester.getRect(find.byType(DropdownBox));
    final card = tester.getRect(find.byType(DropdownOptionList));
    expect(card.top, greaterThanOrEqualTo(field.bottom));
    expect(card.bottom, lessThanOrEqualTo(800));
    expect(card.overlaps(purpose), isFalse);
    expect(find.text('PRIYA'), findsOneWidget);
  });

  test('the list height grows with its options up to the cap', () {
    expect(DropdownOptionList.heightFor(1), 44 + 16);
    expect(DropdownOptionList.heightFor(3), 3 * 44 + 2 * 6 + 16);
    expect(DropdownOptionList.heightFor(20), DropdownOptionList.defaultMaxHeight);
  });
}
