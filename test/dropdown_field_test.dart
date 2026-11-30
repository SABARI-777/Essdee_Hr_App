import 'package:essdee_hr/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _field({String? value, ValueChanged<String>? onChanged}) => MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: DropdownField(
            label: 'Leave Type',
            options: const ['Casual Leave', 'Sick Leave', 'Unpaid Leave'],
            value: value,
            onChanged: onChanged,
          ),
        ),
      ),
    );

void main() {
  testWidgets('shows the hint, opens a full-width list below, and picks an option', (tester) async {
    String? picked;
    await tester.pumpWidget(_field(onChanged: (v) => picked = v));

    expect(find.text('Select leave type'), findsOneWidget);
    expect(find.byType(DropdownOptionRow), findsNothing);

    await tester.tap(find.text('Select leave type'));
    await tester.pumpAndSettle();

    final rows = find.byType(DropdownOptionRow);
    expect(rows, findsNWidgets(3));
    final field = tester.getRect(find.byType(InputDecorator));
    final first = tester.getRect(rows.first);
    expect(first.top, greaterThanOrEqualTo(field.bottom)); // opens below the field
    expect(first.width, closeTo(field.width, 1)); // as wide as the field

    await tester.tap(find.text('Sick Leave'));
    await tester.pumpAndSettle();
    expect(picked, 'Sick Leave');
    expect(find.byType(DropdownOptionRow), findsNothing);
  });

  testWidgets('a locked field shows its value and does not open', (tester) async {
    await tester.pumpWidget(_field(value: 'Casual Leave'));

    await tester.tap(find.text('Casual Leave'));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownOptionRow), findsNothing);
  });
}
