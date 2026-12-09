import 'package:essdee_hr/models/attendance_log.dart';
import 'package:essdee_hr/models/employee.dart';
import 'package:essdee_hr/screens/attendance/attendance_screen.dart';
import 'package:essdee_hr/screens/attendance/widgets/attendance_summary_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/providers/employee/employee_providers.dart';
import 'package:essdee_hr/providers/attendance/attendance_providers.dart';

class FakeAttendanceService extends SampleAttendanceService {
  final List<AttendanceLog> logs;
  FakeAttendanceService(this.logs);

  @override
  Future<List<AttendanceLog>> fetchAttendance({
    required int year,
    required int month,
  }) async =>
      logs.where((l) => l.date.year == year && l.date.month == month).toList();
}

final _logs = [
  AttendanceLog(date: DateTime(2026, 10, 5), status: AttendanceStatus.absent),
  AttendanceLog(
    date: DateTime(2026, 11, 2),
    status: AttendanceStatus.present,
    checkIn: '09:15',
    checkOut: '18:10',
    note: 'Regular shift',
  ),
  AttendanceLog(date: DateTime(2026, 11, 3), status: AttendanceStatus.halfDay),
  AttendanceLog(date: DateTime(2026, 11, 4), status: AttendanceStatus.absent),
  AttendanceLog(
    date: DateTime(2026, 11, 11),
    status: AttendanceStatus.holiday,
    note: 'Company holiday',
  ),
];

/// Fails while [fail] is set, like a server that is down.
class FlakyAttendanceService extends FakeAttendanceService {
  bool fail;
  FlakyAttendanceService(super.logs, {this.fail = false});

  @override
  Future<List<AttendanceLog>> fetchAttendance({required int year, required int month}) async {
    if (fail) throw const ApiException('Cannot reach the server.', kind: ApiErrorKind.noInternet);
    return super.fetchAttendance(year: year, month: month);
  }
}

/// Tall screen so every card is built.
Future<void> pumpAttendance(
  WidgetTester tester, {
  double width = 400,
  double height = 1600,
  AttendanceService? service,
  DateTime? joined,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        attendanceServiceProvider.overrideWithValue(service ?? FakeAttendanceService(_logs)),
        todayProvider.overrideWithValue(DateTime(2026, 11, 20)),
        attendanceStartMonthProvider.overrideWithValue(joined ?? DateTime(2026, 10)),
      ],
      child: const MaterialApp(home: AttendanceScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

String tileCount(WidgetTester tester, String label) {
  final column = find.ancestor(
    // 'Present' etc. also appear in the legend and the day-details badge.
    of: find.descendant(
      of: find.byType(AttendanceSummaryCard),
      matching: find.text(label),
    ),
    matching: find.byType(Column),
  ).first;
  final texts = tester.widgetList<Text>(
    find.descendant(of: column, matching: find.byType(Text)),
  );
  return texts.first.data!;
}

void main() {
  test('calendar starts at the joining month (one year back if unknown)', () async {
    final joined = ProviderContainer(overrides: [
      todayProvider.overrideWithValue(DateTime(2026, 11, 20)),
      currentEmployeeProvider.overrideWith((ref) async =>
          Employee(id: 'E1', name: 'A', designation: '', dateOfJoining: DateTime(2026, 7, 13))),
    ]);
    addTearDown(joined.dispose);
    await joined.read(currentEmployeeProvider.future);
    expect(joined.read(attendanceStartMonthProvider), DateTime(2026, 7, 13));

    final unknown = ProviderContainer(overrides: [
      todayProvider.overrideWithValue(DateTime(2026, 11, 20)),
      currentEmployeeProvider.overrideWith((ref) async => const Employee(id: 'E1', name: 'A', designation: '')),
    ]);
    addTearDown(unknown.dispose);
    await unknown.read(currentEmployeeProvider.future);
    expect(unknown.read(attendanceStartMonthProvider), DateTime(2025, 11));
  });

  testWidgets('opens on the current month with today selected', (tester) async {
    await pumpAttendance(tester);

    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('From Date'), findsOneWidget);
    expect(find.text('20/11/2026'), findsNWidgets(2));
    expect(find.text('Details (20/11/2026)'), findsOneWidget);
    expect(find.text('No Record'), findsOneWidget);
  });

  testWidgets('touch the From day and drag to the To day', (tester) async {
    await pumpAttendance(tester);

    final gesture = await tester.startGesture(tester.getCenter(find.text('2')));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.text('7')));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.text('11')));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('02/11/2026'), findsOneWidget);
    expect(find.text('11/11/2026'), findsOneWidget);
    expect(tileCount(tester, 'Total days'), '4');
    expect(tileCount(tester, 'Present'), '1');
    expect(tileCount(tester, 'Half Day'), '1');
    expect(tileCount(tester, 'Absent'), '1');
    expect(tileCount(tester, 'Holiday'), '1');
  });

  testWidgets('a vertical swipe on the calendar scrolls the page instead of picking days', (tester) async {
    await pumpAttendance(tester, height: 700);
    final before = tester.getTopLeft(find.text('November 2026')).dy;

    await tester.drag(find.text('16'), const Offset(0, -200));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(find.text('November 2026')).dy, lessThan(before));
    expect(find.text('20/11/2026'), findsNWidgets(2)); // the range did not change
  });

  testWidgets('dragging backwards still gives From before To', (tester) async {
    await pumpAttendance(tester);

    final gesture = await tester.startGesture(tester.getCenter(find.text('11')));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.text('3')));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('03/11/2026'), findsOneWidget);
    expect(find.text('11/11/2026'), findsOneWidget);
  });

  testWidgets('dragging into future days stops at today', (tester) async {
    await pumpAttendance(tester);

    final gesture = await tester.startGesture(tester.getCenter(find.text('16')));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.text('27')));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('16/11/2026'), findsOneWidget);
    expect(find.text('20/11/2026'), findsOneWidget);
  });

  testWidgets('tapping a day shows its in/out time and note', (tester) async {
    await pumpAttendance(tester);

    await tester.tap(find.text('2'));
    await tester.pump();

    expect(find.text('Details (02/11/2026)'), findsOneWidget);
    expect(find.text('In: 09:15 AM'), findsOneWidget);
    expect(find.text('Out: 06:10 PM'), findsOneWidget);
    expect(find.text('Regular shift'), findsOneWidget);
  });

  testWidgets('future days cannot be selected', (tester) async {
    await pumpAttendance(tester);

    await tester.tap(find.text('25'));
    await tester.pump();

    expect(find.text('Details (20/11/2026)'), findsOneWidget);
  });

  testWidgets('month navigation stops at joining month and current month',
      (tester) async {
    await pumpAttendance(tester);

    // Already on the current month -> next does nothing.
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsOneWidget);
    // An earlier month points at its first day only, not the whole month; the employee picks the rest.
    expect(find.text('01/10/2026'), findsNWidgets(2)); // From and To
    expect(find.text('31/10/2026'), findsNothing);
    expect(find.text('20/11/2026'), findsNothing);
    expect(find.text('Tap a day to see its details.'), findsNothing); // 1 Oct's details show

    // October is the joining month -> previous does nothing.
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsOneWidget);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('20/11/2026'), findsNWidgets(2)); // back to today

    await tester.tap(find.byTooltip('This month'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('going back to the joining month points at the joining day, not the 1st', (tester) async {
    await pumpAttendance(tester, joined: DateTime(2026, 10, 13));
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('13/10/2026'), findsNWidgets(2));
    expect(find.text('01/10/2026'), findsNothing);
  });

  testWidgets('a range dragged in one month does not stay after changing month', (tester) async {
    await pumpAttendance(tester);
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5').first);
    await tester.pumpAndSettle();
    expect(find.text('05/10/2026'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('05/10/2026'), findsNothing);
    expect(find.text('20/11/2026'), findsNWidgets(2));
  });

  testWidgets('small phone (320 wide): no overflow', (tester) async {
    await pumpAttendance(tester, width: 320);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a load error shows the server reason and retries', (tester) async {
    final service = FlakyAttendanceService(_logs, fail: true);
    await pumpAttendance(tester, service: service);
    expect(find.text("Couldn't load attendance"), findsOneWidget);
    expect(find.text('Cannot reach the server.'), findsOneWidget);

    service.fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('a failed refresh keeps the month on screen with a Retry bar', (tester) async {
    final service = FlakyAttendanceService(_logs);
    await pumpAttendance(tester, service: service);

    service.fail = true;
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining("Couldn't refresh"), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
  });

  for (final scale in [1.3, 1.6, 2.0]) {
    testWidgets('small phone (320 wide) with text at ${scale}x: no overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpAttendance(tester, width: 320);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}

