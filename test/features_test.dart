import 'dart:async';

import 'package:essdee_hr/widgets/widgets.dart';
import 'package:essdee_hr/constants/app_colors.dart';
import 'package:essdee_hr/screens/evaluation/widgets/evaluation_sections.dart';
import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/router/app_router.dart';
import 'package:essdee_hr/models/employee.dart';
import 'package:essdee_hr/models/hr_request.dart';
import 'package:essdee_hr/models/evaluation.dart' as model;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/providers/employee/employee_providers.dart';

/// Sample evaluation whose save always fails like the server can.
class _FailingSaveService extends SampleEvaluationService {
  _FailingSaveService() : super(SampleData());

  @override
  Future<void> saveEvaluation(model.Evaluation evaluation) async =>
      throw const ApiException('Server error');
}

/// Saves only when [done] completes.
class _SlowSaveService extends SampleEvaluationService {
  _SlowSaveService() : super(SampleData());
  final done = Completer<void>();

  @override
  Future<void> saveEvaluation(model.Evaluation evaluation) => done.future;
}

/// A form whose HR template has two questions of its own.
class _TwoQuestionService extends SampleEvaluationService {
  _TwoQuestionService() : super(SampleData());

  @override
  Future<model.Evaluation> fetchEvaluation() async => const model.Evaluation(
        formId: 'EE-9',
        questions: [
          model.EvaluationQuestion('Safety', 'Follows the safety rules.'),
          model.EvaluationQuestion('Teamwork', 'Helps others.'),
        ],
      );
}

class _UnreachableEmployeeService extends SampleEmployeeService {
  _UnreachableEmployeeService() : super(SampleData());

  @override
  Future<Employee> fetchCurrentEmployee() async =>
      throw const ApiException('No internet', kind: ApiErrorKind.noInternet);
}

class _NoTeamEmployeeService extends SampleEmployeeService {
  _NoTeamEmployeeService() : super(SampleData());

  @override
  Future<Employee> fetchCurrentEmployee() async =>
      const Employee(id: 'E1', name: 'JOHN', designation: '');
}

/// Home is opened first so "Back" has somewhere to go.
Future<void> openAt(
  WidgetTester tester,
  String location, {
  Size size = const Size(420, 2400), // tall: ListViews build everything
  EvaluationService? evaluation,
  EmployeeService? employee,
  RequestService? requests,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (evaluation != null) evaluationServiceProvider.overrideWithValue(evaluation),
        if (employee != null) employeeServiceProvider.overrideWithValue(employee),
        if (requests != null) requestServiceProvider.overrideWithValue(requests),
      ],
      child: const MyApp(),
    ),
  );
  AppRouter.router.go('/home');
  await tester.pumpAndSettle();
  if (location != '/home') {
    AppRouter.router.push(location);
    await tester.pumpAndSettle();
  }
}

void main() {
  group('Requests tab', () {
    testWidgets('approve a team request from the details sheet', (tester) async {
      await openAt(tester, '/home');
      await tester.tap(find.text('Team Requests'));
      await tester.pumpAndSettle();

      expect(find.text('Approval requests'), findsOneWidget);
      expect(find.text('EMMA'), findsOneWidget);

      await tester.tap(find.text('EMMA'));
      await tester.pumpAndSettle();
      expect(find.text('Leave Dates'), findsOneWidget);

      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();

      expect(find.text('Request approved.'), findsOneWidget);
      // The list refreshes in the background after a fake network delay, so wait.
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('EMMA'), findsNothing);
    });

    testWidgets('switching category shows that category', (tester) async {
      await openAt(tester, '/home');
      await tester.tap(find.text('Team Requests'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Comp Off'));
      await tester.pumpAndSettle();
      expect(find.text('MAX'), findsOneWidget); // CA0 waits for me
      expect(find.text('Comp Off Request'), findsNothing); // mine are not here

      await tester.tap(find.text('My Requests'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Comp Off'));
      await tester.pumpAndSettle();
      expect(find.text('Comp Off Request'), findsOneWidget); // my approved CR1
      expect(find.text('MAX'), findsNothing);
    });

    testWidgets('My Requests: All shows everything, the filter narrows it', (tester) async {
      await openAt(tester, '/home');
      await tester.tap(find.text('My Requests'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Miss Punch'));
      await tester.pumpAndSettle();
      expect(find.byType(ChoiceChip), findsNothing); // no chip buttons
      expect(find.text('Miss Punch Request'), findsOneWidget); // my rejected MR1

      await tester.tap(find.byTooltip('Filter'));
      await tester.pumpAndSettle();
      // A small menu right under the pill, lined up on its right edge.
      final pill = tester.getRect(find.byTooltip('Filter'));
      final menu = tester.getRect(find.byType(DropdownOptionList));
      expect(menu.right, moreOrLessEquals(pill.right));
      expect(menu.top, greaterThan(pill.bottom));
      expect(menu.width, 130);
      expect(menu.height, lessThan(120));
      await tester.tap(find.text('Approved').last);
      await tester.pumpAndSettle();
      expect(find.text('No approved miss punch requests'), findsOneWidget);

      await tester.tap(find.byTooltip('Filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rejected').last);
      await tester.pumpAndSettle();
      expect(find.text('Miss Punch Request'), findsOneWidget);
    });

    testWidgets('tabs slide sideways and keep their state', (tester) async {
      await openAt(tester, '/home', size: const Size(420, 800));
      final greeting = find.textContaining('Hey,');
      expect(greeting, findsOneWidget);

      await tester.tap(find.text('My Requests'));
      await tester.pump(); // start
      await tester.pump(const Duration(milliseconds: 100));
      // Mid-slide: Home moving out to the left, My Requests coming in from the right.
      expect(greeting, findsOneWidget);
      expect(tester.getTopLeft(greeting).dx, lessThan(0));
      expect(tester.getTopLeft(find.byTooltip('Filter')).dx, greaterThan(300));

      await tester.pumpAndSettle();
      expect(greeting, findsNothing); // Home is hidden once the slide ends

      // State survives switching away and back.
      await tester.tap(find.text('Comp Off'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('My Requests'));
      await tester.pumpAndSettle();
      expect(find.text('Comp Off requests'), findsOneWidget);
    });

    testWidgets('the floating tab bar never covers the bottom button', (tester) async {
      await openAt(tester, '/home', size: const Size(420, 800));
      await tester.tap(find.text('Team Requests'));
      await tester.pumpAndSettle();

      final pill = tester.getRect(find.descendant(
        of: find.byType(FloatingNavBar),
        matching: find.byType(Container),
      ).first);
      final button = tester.getRect(find.text('Approved and Rejected Requests'));
      expect(button.bottom, lessThanOrEqualTo(pill.top));
    });

    testWidgets('no Team Requests tab when nobody reports to me', (tester) async {
      await openAt(tester, '/home', employee: _NoTeamEmployeeService());
      expect(find.text('My Requests'), findsOneWidget);
      expect(find.text('Team Requests'), findsNothing);
    });

    testWidgets('approved / rejected page: chips + filter', (tester) async {
      await openAt(tester, '/requests/reviewed/leave');

      // Leaves 0,2,4 approved -> EMMA, OLIVIA, DAVID
      expect(find.text('EMMA'), findsOneWidget);
      expect(find.text('MAX'), findsNothing);

      await tester.tap(find.text('Rejected'));
      await tester.pumpAndSettle();
      expect(find.text('MAX'), findsOneWidget);
      expect(find.text('EMMA'), findsNothing);
    });
  });

  group('Request form', () {
    testWidgets('system Back with a dropdown open: the list leaves with the page', (tester) async {
      await openAt(tester, '/request/new/leave');
      await tester.tap(find.text('Select leave type'));
      await tester.pumpAndSettle();
      expect(find.byType(DropdownOptionList), findsOneWidget);

      await tester.binding.handlePopRoute(); // Android back, not a tap
      await tester.pump(); // the very first frame of the page leaving
      expect(find.byType(DropdownOptionList), findsNothing);
      await tester.pump(const Duration(milliseconds: 50)); // mid page transition
      expect(find.byType(DropdownOptionList), findsNothing);

      await tester.pumpAndSettle();
      expect(find.byType(DropdownOptionList), findsNothing); // not left on Home
      expect(find.textContaining('Hey,'), findsOneWidget);
    });

    testWidgets('new leave: missing type shows a message', (tester) async {
      await openAt(tester, '/request/new/leave');
      expect(find.text('New Leave Application'), findsOneWidget);

      await tester.tap(find.text('Save request'));
      await tester.pump();
      expect(find.text('Please select leave type'), findsOneWidget);
    });

    for (final (route, title) in [
      ('/request/new/leave', 'Please select leave type'),
      ('/request/new/permission', 'Please select permission type'),
      ('/request/new/missPunch', 'Please select a date'),
      ('/request/new/compOff', 'Please select worked date'),
    ]) {
      testWidgets('empty form at $route says what is missing first: $title', (tester) async {
        await openAt(tester, route);
        await tester.tap(find.textContaining(RegExp('^(Save|Submit)')).first);
        await tester.pump();
        expect(find.text(title), findsOneWidget);
      });
    }

    testWidgets('saving a miss punch on a leave day says so and saves nothing', (tester) async {
      final requests = _OnLeaveEveryDay(SampleData());
      await openAt(tester, '/request/M101', requests: requests);
      await tester.enterText(find.byType(TextField), 'Forgot to punch out');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(find.text('Clashes with another request'), findsOneWidget);
      expect(find.text('You are on leave on 24/10/2026.'), findsOneWidget);
      expect(requests.saved, 0);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Forgot to punch out'), findsOneWidget); // still on the form
    });

    testWidgets('a draft permission dated tomorrow is refused on Save', (tester) async {
      final data = SampleData();
      final now = DateTime.now();
      final requests = SampleRequestService(data);
      final p101 = data.requests.firstWhere((r) => r.id == 'P101');
      final tomorrow = DateTime(now.year, now.month, now.day + 1);
      data.requests.add(HrRequest(
          id: 'P-TOMORROW', category: p101.category, employee: p101.employee, employeeId: p101.employeeId,
          type: p101.type, fromDate: tomorrow, toDate: tomorrow, startTime: p101.startTime, endTime: p101.endTime,
          reason: p101.reason, approver: p101.approver, approverId: p101.approverId));
      await openAt(tester, '/request/P-TOMORROW', requests: requests);
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(find.text('A permission can only be for today or an earlier day.'), findsOneWidget);
    });

    testWidgets('a miss punch date can be picked up to today, not later', (tester) async {
      await openAt(tester, '/request/new/missPunch');
      await tester.tap(find.text('dd/mm/yyyy').first);
      await tester.pumpAndSettle();

      final picker = tester.widget<DatePickerDialog>(find.byType(DatePickerDialog));
      expect(picker.lastDate, DateUtils.dateOnly(DateTime.now()));
    });

    testWidgets('a draft with its reason cleared asks for the reason', (tester) async {
      await openAt(tester, '/request/M101');
      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.text('Save changes'));
      await tester.pump();
      expect(find.text('Please enter reason'), findsOneWidget);
    });

    testWidgets('edit my draft and save', (tester) async {
      await openAt(tester, '/request/M101');
      expect(find.text('Punch Request'), findsOneWidget);
      expect(find.byTooltip('Delete request'), findsOneWidget); // my own pending request

      await tester.enterText(find.byType(TextField), 'Updated reason');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(find.text('Request saved.'), findsOneWidget);
      expect(find.text('Hey, JOHN 👋'), findsOneWidget);
    });

    testWidgets('approved request is read-only', (tester) async {
      await openAt(tester, '/request/LR1');
      expect(find.byTooltip('Delete request'), findsNothing);
      expect(find.text('Save changes'), findsNothing);
      expect(find.text('Attach images or documents'), findsNothing);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    });

    testWidgets('employee details show the employee id and the name', (tester) async {
      await openAt(tester, '/request/LR1');
      expect(find.text('EE-00237'), findsOneWidget);
      expect(find.text('JOHN'), findsWidgets);
    });

    testWidgets("team member's pending request shows Reject / Accept", (tester) async {
      await openAt(tester, '/request/LA0');
      expect(find.text('Reject'), findsOneWidget);
      expect(find.text('Approve'), findsOneWidget); // same word as the details sheet
      expect(find.text('EMMA'), findsWidgets);
      // Approvers approve or reject; only the employee can delete.
      expect(find.byTooltip('Delete request'), findsNothing);
    });
  });

  group('Notifications', () {
    testWidgets('mark all read clears dots and the bell badge', (tester) async {
      await openAt(tester, '/notifications');
      expect(find.byKey(const ValueKey('unread-dot')), findsWidgets);

      await tester.tap(find.text('Mark all read'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('unread-dot')), findsNothing);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
    });

    testWidgets('mark all read on a tab marks only that tab', (tester) async {
      await openAt(tester, '/notifications');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Evaluation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark all read'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('unread-dot')), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('unread-dot')), findsWidgets);
    });

    testWidgets('Evaluation chip filters the list', (tester) async {
      await openAt(tester, '/notifications');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Evaluation'));
      await tester.pumpAndSettle();
      expect(find.text('New evaluation form'), findsOneWidget);
      expect(find.textContaining('needs your approval'), findsNothing);
    });
  });

  group('Evaluation', () {
    testWidgets('filled stars are the brand dark purple', (tester) async {
      await openAt(tester, '/evaluation/form', size: const Size(420, 9000));
      await tester.tap(find.byTooltip('Rate 3').first);
      await tester.pumpAndSettle();

      final stars = tester.widgetList<Icon>(find.descendant(
        of: find.byType(RatingRow).first,
        matching: find.byType(Icon),
      )).toList();
      expect([for (final s in stars) s.color], [
        AppColors.accent, AppColors.accent, AppColors.accent, // 3 filled
        AppColors.muted, AppColors.muted,
      ]);
    });

    testWidgets('back with unsaved changes asks: Keep editing stays, Leave goes back', (tester) async {
      await openAt(tester, '/evaluation/form', size: const Size(420, 9000));

      await tester.enterText(find.byType(TextField).first, 'Half typed');
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Leave without saving?'), findsOneWidget);
      expect(find.byType(WarningDialog), findsOneWidget); // same style as the submit alert

      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('Self Evaluation'), findsOneWidget);
      expect(find.text('Half typed'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(find.text('Self Evaluation'), findsNothing);
    });

    testWidgets('request form: back with a typed reason asks first; without changes it just goes', (tester) async {
      await openAt(tester, '/request/new/leave');
      final title = find.textContaining('New ');
      expect(title, findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Leave without saving?'), findsNothing);
      expect(title, findsNothing);

      AppRouter.router.push('/request/new/leave');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Fever');
      await tester.pump();
      expect(await tester.binding.handlePopRoute(), isTrue); // system Back
      await tester.pumpAndSettle();
      expect(find.text('Leave without saving?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('Fever'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(title, findsNothing);
    });

    testWidgets('phone Back with unsaved changes asks too, and Leave goes back', (tester) async {
      await openAt(tester, '/evaluation/form', size: const Size(420, 9000));
      await tester.enterText(find.byType(TextField).first, 'Half typed');

      expect(await tester.binding.handlePopRoute(), isTrue); // handled: the app stays open
      await tester.pumpAndSettle();
      expect(find.text('Leave without saving?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('Half typed'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(find.text('Self Evaluation'), findsNothing);
    });

    testWidgets('phone Back with nothing changed leaves the form at once', (tester) async {
      await openAt(tester, '/evaluation/form', size: const Size(420, 9000));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Leave without saving?'), findsNothing);
      expect(find.text('Self Evaluation'), findsNothing);
    });

    testWidgets('Back does nothing while the evaluation is saving', (tester) async {
      final service = _SlowSaveService();
      await openAt(tester, '/evaluation/form', size: const Size(420, 9000), evaluation: service);
      await tester.enterText(find.byType(TextField).first, 'Half typed');
      await tester.tap(find.text('Save draft'));
      await tester.pump();

      await tester.tap(find.byTooltip('Back'));
      await tester.pump(const Duration(milliseconds: 500)); // the spinner never settles
      expect(find.text('Leave without saving?'), findsNothing);
      expect(find.text('Self Evaluation'), findsOneWidget);

      service.done.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('a future goal needs a Timeline, as the server requires', (tester) async {
      await openAt(tester, '/evaluation/form', size: const Size(420, 9000));
      await tester.tap(find.byTooltip('Add future goal'));
      await tester.pumpAndSettle();
      final fields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
      await tester.enterText(fields.at(0), 'Flutter');
      await tester.enterText(fields.at(1), 'Learn more');
      await tester.enterText(fields.at(2), 'Ship v2');

      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.text('Please enter Timeline'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget); // still open
    });

    testWidgets('the form shows the questions HR set up on the server', (tester) async {
      await openAt(tester, '/evaluation/form', size: const Size(420, 9000), evaluation: _TwoQuestionService());

      expect(find.byType(EvaluationTopicCard), findsNWidgets(2));
      expect(find.text('1. Safety'), findsOneWidget);
      expect(find.text('Helps others.'), findsOneWidget);
      expect(find.text('1. ${model.defaultEvaluationQuestions.first.criteria}'), findsNothing);
    });

    testWidgets('back without changes leaves without asking', (tester) async {
      await openAt(tester, '/evaluation/form', size: const Size(420, 9000));

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      expect(find.text('Leave without saving?'), findsNothing);
      expect(find.text('Self Evaluation'), findsNothing);
    });

    testWidgets('topic descriptions are 14px with no "Rating" label; text cards have bold titles', (tester) async {
      await openAt(tester, '/evaluation/form', size: const Size(420, 9000));

      expect(find.text('Rating *'), findsNothing);
      // Bold card titles, like Goal Achievements, with no repeated label.
      for (final title in ['Key Strengths', 'Areas of Improvement', 'Goal Achievements']) {
        final text = tester.widget<Text>(find.text(title));
        expect(text.style?.fontWeight, FontWeight.w600, reason: title);
      }
      final description = tester.widget<Text>(find.text(model.defaultEvaluationQuestions.first.description));
      expect(description.style?.fontSize, 14);
    });

    testWidgets('add goal dialogs use the full screen width', (tester) async {
      await openAt(tester, '/evaluation/form', size: const Size(420, 9000));

      for (final tooltip in ['Add goal achievement', 'Add future goal']) {
        await tester.tap(find.byTooltip(tooltip));
        await tester.pumpAndSettle();
        final card = find.descendant(of: find.byType(AlertDialog), matching: find.byType(Material)).first;
        expect(tester.getSize(card).width, 420 - 16, reason: tooltip); // 8px margin each side
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('submit needs every section, then locks the form', (tester) async {
      await openAt(tester, '/evaluation/form', size: const Size(420, 9000));

      Future<void> expectProblem(String message) async {
        await tester.tap(find.text('Submit'));
        await tester.pumpAndSettle();
        expect(find.text('Complete your evaluation!'), findsOneWidget);
        expect(find.textContaining('Action Required: $message', findRichText: true), findsOneWidget,
            reason: message);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
      }

      Future<void> addThroughDialog(String tooltip) async {
        await tester.tap(find.byTooltip(tooltip));
        await tester.pumpAndSettle();
        final fields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
        for (var i = 0; i < fields.evaluate().length; i++) {
          await tester.enterText(fields.at(i), '$tooltip $i');
        }
        final status = find.descendant(of: find.byType(AlertDialog), matching: find.byType(DropdownBox));
        if (status.evaluate().isNotEmpty) {
          // Status is required on the server: Save asks for it first.
          await tester.tap(find.text('Save'));
          await tester.pump();
          expect(find.text('Please select Status'), findsOneWidget);
          await tester.tap(status);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Achieved'));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
      }

      // One message for all the ratings and explanations, even when only one is missing.
      final topics = model.defaultEvaluationQuestions.length;
      await expectProblem('Please give a rating and explanation for all $topics sections.');
      final fours = find.byTooltip('Rate 4');
      final boxes = find.byType(TextField);
      for (var i = 0; i < topics; i++) {
        await tester.tap(fours.at(i));
        if (i > 0) await tester.enterText(boxes.at(i), 'Explanation $i');
      }
      await tester.pump();
      await expectProblem('Please give a rating and explanation for all $topics sections.');
      await tester.enterText(boxes.at(0), 'Explanation 0');
      await tester.pump();

      // Then one message per goal section; the text sections are optional.
      await expectProblem('Please add at least one Goal Achievement.');
      await addThroughDialog('Add goal achievement');
      await expectProblem('Please add at least one Future Goal.');
      await addThroughDialog('Add future goal');

      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();

      expect(find.text('Evaluation submitted.'), findsOneWidget);
      expect(find.text('Save draft'), findsNothing);
      expect(find.byIcon(Icons.add_rounded), findsNothing);
    });

    testWidgets('a failed draft save shows the error and stops loading', (tester) async {
      await openAt(tester, '/evaluation/form',
          size: const Size(420, 9000), evaluation: _FailingSaveService());

      await tester.tap(find.text('Save draft'));
      await tester.pumpAndSettle();

      expect(find.text('Server error'), findsOneWidget);
      expect(find.text('Evaluation draft saved.'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      final saveDraft = tester.widget<ButtonStyleButton>(
          find.ancestor(of: find.text('Save draft'), matching: find.bySubtype<ButtonStyleButton>()));
      expect(saveDraft.onPressed, isNotNull);
    });

    testWidgets('add a future goal through the dialog', (tester) async {
      await openAt(tester, '/evaluation/form', size: const Size(420, 9000));

      await tester.tap(find.byTooltip('Add future goal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.text('Please enter Goal Area'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'Learn Riverpod');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Learn Riverpod'), findsOneWidget);
    });
  });

  group('Profile', () {
    testWidgets('info sheet shows company details', (tester) async {
      await openAt(tester, '/profile');
      await tester.tap(find.text('Company Information'));
      await tester.pumpAndSettle();
      expect(find.text('Essdee Knitting Mills Private Limited'), findsOneWidget);
      expect(find.text('MICHAEL BROWN'), findsOneWidget);
      // It is a popup over the Profile page, not a new page.
      expect(find.text('Log Out'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('MICHAEL BROWN'), findsNothing);
    });

    testWidgets('log out asks first, then returns to login', (tester) async {
      await openAt(tester, '/profile');
      await tester.tap(find.text('Log Out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(find.text('Send OTP'), findsOneWidget);
    });

    testWidgets('log out still works when the profile cannot load', (tester) async {
      await openAt(tester, '/profile', employee: _UnreachableEmployeeService());
      await tester.tap(find.text('Log Out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(find.text('Send OTP'), findsOneWidget);
    });
  });

  // Every page on a small phone: any RenderFlex overflow fails the test.
  for (final route in [
    '/requests/list/drafts/leave',
    '/requests/reviewed/permission',
    '/request/new/leave',
    '/request/new/permission',
    '/request/new/missPunch',
    '/request/new/compOff',
    '/request/L102',
    '/notifications',
    '/profile',
    '/evaluation/form',
  ]) {
    testWidgets('small phone (320 wide): no overflow on $route', (tester) async {
      await openAt(tester, route, size: const Size(320, 640));
      expect(tester.takeException(), isNull);
    });
  }

  // Large text (accessibility font size) on a small phone.
  for (final route in [
    '/login',
    '/otp-verification',
    '/update',
    '/home',
    '/my-requests',
    '/team-requests',
    '/evaluation',
    '/attendance',
    '/requests/list/drafts/leave',
    '/requests/reviewed/permission',
    '/request/new/leave',
    '/request/new/permission',
    '/request/new/missPunch',
    '/request/new/compOff',
    '/request/L102',
    '/notifications',
    '/profile',
    '/evaluation/form',
  ]) {
    testWidgets('small phone with 1.3x text: no overflow on $route', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      if (route == '/login' || route == '/otp-verification' || route == '/update') {
        await openAt(tester, '/home', size: const Size(320, 640));
        AppRouter.updateRequired.value = route == '/update';
        addTearDown(() => AppRouter.updateRequired.value = false);
        AppRouter.router.go(route, extra: '9876543210');
        await tester.pumpAndSettle();
      } else if (route.startsWith('/my-') || route.startsWith('/team-') || route == '/evaluation') {
        await openAt(tester, '/home', size: const Size(320, 640));
        AppRouter.router.go(route);
        await tester.pumpAndSettle();
      } else {
        await openAt(tester, route, size: const Size(320, 640));
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final tab in ['/home', '/my-requests', '/evaluation', '/notifications', '/profile', '/request/L102']) {
    testWidgets('landscape phone: no overflow on $tab', (tester) async {
      await openAt(tester, '/home', size: const Size(740, 360));
      tab.startsWith('/request') || tab == '/notifications' || tab == '/profile'
          ? AppRouter.router.push(tab)
          : AppRouter.router.go(tab);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('goal row buttons and rating stars are 48 dp touch targets', (tester) async {
    await openAt(tester, '/evaluation/form', size: const Size(320, 9000));
    await tester.tap(find.byTooltip('Add future goal'));
    await tester.pumpAndSettle();
    final fields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
    for (var i = 0; i < fields.evaluate().length; i++) {
      await tester.enterText(fields.at(i), 'Goal $i');
    }
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    for (final button in [find.byTooltip('Edit').first, find.byTooltip('Delete').first, find.byTooltip('Rate 1').first]) {
      final size = tester.getSize(button);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet or web: the app stays phone width, centred', (tester) async {
    await openAt(tester, '/home', size: const Size(1280, 900));
    final scaffold = tester.getRect(find.byType(Scaffold).first);
    expect(scaffold.width, PhoneWidth.maxWidth);
    expect(scaffold.center.dx, 640);
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape phone: Team Requests still shows its list', (tester) async {
    await openAt(tester, '/home', size: const Size(740, 360));
    AppRouter.router.go('/team-requests');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final list = tester.getRect(find.byType(Scrollable).last);
    expect(list.height, greaterThan(120));
  });

  testWidgets('unread notifications have the visible pink border', (tester) async {
    await openAt(tester, '/notifications');
    final unreadDots = find.byKey(const ValueKey('unread-dot')).evaluate().length;
    final pinkCards = tester.widgetList<AppCard>(find.byType(AppCard)).where((c) => c.borderColor == AppColors.midLine);
    expect(unreadDots, greaterThan(0));
    expect(pinkCards.length, unreadDots);
  });

  testWidgets('system Back on a tab goes Home; on Home it asks before leaving', (tester) async {
    await openAt(tester, '/home');
    for (final tab in ['My Requests', 'Team Requests', 'Evaluation']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(await tester.binding.handlePopRoute(), isTrue, reason: tab); // handled, app stays
      await tester.pumpAndSettle();
      expect(find.textContaining('Hey,'), findsOneWidget, reason: tab);
    }
    expect(await tester.binding.handlePopRoute(), isTrue); // Home: the app asks first
    await tester.pumpAndSettle();
    expect(find.text('Exit Essdee HR?'), findsOneWidget);
  });

  testWidgets('small phone (320 wide): four tabs fit on every tab', (tester) async {
    await openAt(tester, '/home', size: const Size(320, 640));
    for (final tab in ['My Requests', 'Team Requests', 'Evaluation', 'Home']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
  });

  testWidgets('a failed background refresh keeps the request form and what was typed', (tester) async {
    final employee = _FailsAfterFirstLoad();
    await openAt(tester, '/request/new/permission', employee: employee);
    await tester.enterText(find.byType(TextField).last, 'Bank visit');
    await tester.pump();

    final container = ProviderScope.containerOf(tester.element(find.byType(MyApp)));
    container.invalidate(currentEmployeeProvider);
    await tester.pumpAndSettle();

    expect(employee.calls, greaterThan(1)); // the refresh ran and failed
    expect(find.text("Couldn't load the request"), findsNothing);
    expect(find.text('Bank visit'), findsOneWidget);
  });
}

class _FailsAfterFirstLoad extends SampleEmployeeService {
  int calls = 0;

  _FailsAfterFirstLoad() : super(SampleData());

  @override
  Future<Employee> fetchCurrentEmployee() async {
    if (++calls > 1) throw const ApiException('No internet', kind: ApiErrorKind.noInternet);
    return super.fetchCurrentEmployee();
  }
}

/// I am on leave on whatever day is asked about.
class _OnLeaveEveryDay extends SampleRequestService {
  int saved = 0;
  _OnLeaveEveryDay(super.data);

  @override
  Future<List<HrRequest>> fetchMyRequestsBetween(DateTime from, DateTime to) async => [
        HrRequest(id: 'L-ALL', category: RequestCategory.leave, employee: 'JOHN', employeeId: data.me.id,
            fromDate: from, toDate: to, status: RequestStatus.approved),
      ];

  @override
  Future<HrRequest> saveRequest(HrRequest request) {
    saved++;
    return super.saveRequest(request);
  }
}
