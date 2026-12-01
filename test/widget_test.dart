import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/constants/app_colors.dart';
import 'package:essdee_hr/widgets/feedback/dialogs.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('ESSDEE HR login route test', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MyApp()));

    expect(find.text('Login to Essdee HRMS'), findsOneWidget);

    expect(find.text('Send OTP'), findsOneWidget);
  });

  testWidgets('confirm dialogs use the white and purple alert design', (tester) async {
    late BuildContext screen;
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: Builder(builder: (context) {
        screen = context;
        return const Scaffold();
      }),
    ));

    showConfirm(screen, 'Submit evaluation?', 'After submitting you can no longer edit it.');
    await tester.pumpAndSettle();

    expect(find.byType(WarningDialog), findsOneWidget);
    final dialog = find.descendant(of: find.byType(WarningDialog), matching: find.byType(Material)).first;
    final material = tester.widget<Material>(dialog);
    expect(material.color, Colors.white);
    expect(material.surfaceTintColor, Colors.transparent);
    final confirm = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirm'));
    expect(confirm.style?.backgroundColor?.resolve({}), AppColors.accent);
  });

  testWidgets('leave-without-saving alert uses the brand purple, not red', (tester) async {
    late BuildContext screen;
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: Builder(builder: (context) {
        screen = context;
        return const Scaffold();
      }),
    ));

    confirmLeaveWithoutSaving(screen);
    await tester.pumpAndSettle();

    final title = tester.widget<Text>(find.text('Leave without saving?'));
    expect(title.style?.color, AppColors.accent);
    final leave = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Leave'));
    expect(leave.style?.backgroundColor?.resolve({}), AppColors.accent);
  });
}
