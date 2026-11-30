import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/core/routes/app_router.dart';
import 'package:essdee_hr/screens/login/otp_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // ---------- Helpers ----------
  Future<void> pumpOtpScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: EssdeeOtpScreen(phoneNumber: '+91 9876543210')),
    );
  }

  Finder otpBox(int i) => find.byType(TextField).at(i);

  String boxText(WidgetTester tester, int i) =>
      tester.widget<TextField>(otpBox(i)).controller!.text;

  bool boxHasFocus(WidgetTester tester, int i) =>
      tester.widget<TextField>(otpBox(i)).focusNode!.hasFocus;

  List<String> allBoxes(WidgetTester tester) =>
      List.generate(4, (i) => boxText(tester, i));

  Future<void> typeEachDigit(WidgetTester tester, String code) async {
    for (int i = 0; i < code.length; i++) {
      await tester.enterText(otpBox(i), code[i]);
      await tester.pump();
    }
  }

  // ---------- OTP screen ----------
  group('OTP screen', () {
    testWidgets('normal typing fills boxes and moves focus forward',
        (tester) async {
      await pumpOtpScreen(tester);
      await tester.enterText(otpBox(0), '1');
      await tester.pump();
      expect(boxHasFocus(tester, 1), isTrue);

      await typeEachDigit(tester, '1234');
      expect(allBoxes(tester), ['1', '2', '3', '4']);
    });

    testWidgets('BUG FIX: typing into a filled box does not overwrite box 1',
        (tester) async {
      await pumpOtpScreen(tester);
      await typeEachDigit(tester, '1234');

      // Box 2 has "2"; user types "9" after it -> raw value becomes "29".
      await tester.enterText(otpBox(1), '29');
      await tester.pump();

      expect(allBoxes(tester), ['1', '9', '3', '4']);
      expect(boxHasFocus(tester, 2), isTrue);
    });

    testWidgets('typing with cursor BEFORE the old digit keeps the new digit',
        (tester) async {
      await pumpOtpScreen(tester);
      await typeEachDigit(tester, '1234');

      // Box 3 has "3"; cursor at start, user types "8" -> "83", cursor at 1.
      await tester.showKeyboard(otpBox(2));
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '83',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      await tester.pump();

      expect(allBoxes(tester), ['1', '2', '8', '4']);
    });

    testWidgets('pasting full OTP into first box fills all boxes',
        (tester) async {
      await pumpOtpScreen(tester);
      await tester.enterText(otpBox(0), '5678');
      await tester.pump();

      expect(allBoxes(tester), ['5', '6', '7', '8']);
      expect(boxHasFocus(tester, 3), isTrue);
    });

    testWidgets('pasting full OTP into a middle box still fills from box 1',
        (tester) async {
      await pumpOtpScreen(tester);
      await tester.enterText(otpBox(2), '5678');
      await tester.pump();

      expect(allBoxes(tester), ['5', '6', '7', '8']);
    });

    testWidgets('deleting a digit moves focus back', (tester) async {
      await pumpOtpScreen(tester);
      await typeEachDigit(tester, '12');

      await tester.enterText(otpBox(1), '');
      await tester.pump();

      expect(allBoxes(tester), ['1', '', '', '']);
      expect(boxHasFocus(tester, 0), isTrue);
    });

    testWidgets('NEW: backspace in an EMPTY box clears previous box & goes back',
        (tester) async {
      await pumpOtpScreen(tester);
      await typeEachDigit(tester, '123');
      expect(boxHasFocus(tester, 3), isTrue); // box 4 focused, empty

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();

      expect(allBoxes(tester), ['1', '2', '', '']);
      expect(boxHasFocus(tester, 2), isTrue);
    });

    testWidgets('backspace in the FIRST empty box does nothing / no crash',
        (tester) async {
      await pumpOtpScreen(tester);
      await tester.tap(otpBox(0));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();

      expect(allBoxes(tester), ['', '', '', '']);
      expect(boxHasFocus(tester, 0), isTrue);
    });

    testWidgets('resend is offered only after the cooldown', (tester) async {
      await pumpOtpScreen(tester);
      await tester.pump();
      expect(find.text('Resend in 0:30'), findsOneWidget);
      expect(find.text('Resend the code'), findsNothing);

      await tester.pump(const Duration(seconds: 30));
      expect(find.text('Resend the code'), findsOneWidget);
    });

    testWidgets('Login with incomplete OTP shows validation error',
        (tester) async {
      await pumpOtpScreen(tester);
      await typeEachDigit(tester, '12');

      await tester.tap(find.text('Login'));
      await tester.pump();

      expect(find.text('Please enter all 4 digits of the OTP'), findsOneWidget);
    });
  });

  // ---------- Full flow through GoRouter ----------
  group('Login flow', () {
    // AppRouter.router is static (shared by all tests) -> reset it.
    setUp(() => AppRouter.router.go('/login'));

    testWidgets('invalid mobile number shows error and stays on login',
        (tester) async {
      await tester.pumpWidget(const ProviderScope(child: MyApp()));
      await tester.enterText(find.byType(TextFormField), '12345');
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();

      // The TextFormField also renders this text internally (hidden with
      // fontSize 0), so we check the visible red error row via its icon.
      expect(find.text('Please enter a valid 10-digit mobile number'),
          findsWidgets);
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      expect(find.text('Send OTP'), findsOneWidget);
    });

    testWidgets('valid number -> OTP screen -> edit returns with number filled',
        (tester) async {
      await tester.pumpWidget(const ProviderScope(child: MyApp()));
      await tester.enterText(find.byType(TextFormField), '9876543210');
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();

      expect(find.text('Enter the OTP sent to +91 9876543210'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Send OTP'), findsOneWidget);
      expect(find.text('9876543210'), findsOneWidget);
    });
  });
}
