import 'package:essdee_hr/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('chips sit at the left even inside a centring column', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              ChoiceChipsRow(
                options: const ['Approved', 'Rejected'],
                selected: 'Approved',
                onSelected: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(tester.getTopLeft(find.byType(ChoiceChip).first).dx, 0);
  });
}
