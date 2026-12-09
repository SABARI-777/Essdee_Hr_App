import 'dart:async';
import 'dart:typed_data';

import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/router/app_router.dart';
import 'package:essdee_hr/models/evaluation.dart';
import 'package:essdee_hr/models/hr_request.dart';
import 'package:essdee_hr/providers/core/device_providers.dart';
import 'package:essdee_hr/utils/open_file/open_file_error.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;
import 'package:material_ui/material_ui.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';

class FakeAttachmentPicker implements AttachmentPicker {
  List<Attachment> next = [];

  @override
  Future<List<Attachment>> pick() async => next;
}

/// Records each save and fails the first one as if an attachment upload broke.
class _FailingUploadRequests extends SampleRequestService {
  _FailingUploadRequests() : super(SampleData());

  final savedIds = <String>[];

  @override
  Future<HrRequest> saveRequest(HrRequest request) async {
    savedIds.add(request.id);
    if (savedIds.length == 1) throw const ApiException('The request was saved, but "a.pdf" could not be uploaded.');
    return super.saveRequest(request);
  }
}

void main() {
  group('Saving on the device', () {
    // Real time passes here, so the fake delay is real: keep tests few.

    test('a saved request is still there after a restart', () async {
      final storage = MemoryStorage();
      final first = AppServices.sample(storage: storage);
      await first.requests.saveRequest(HrRequest(
        id: 'NEW1',
        category: RequestCategory.leave,
        employee: 'JOHN',
        employeeId: 'EE-00237',
        type: 'Casual Leave',
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 2),
        reason: 'Trip',
        approver: 'EMMA',
        attachments: const [Attachment(name: 'ticket.pdf', sizeBytes: 2048)],
      ));

      final afterRestart = AppServices.sample(storage: storage);
      final mine = await afterRestart.requests.fetchMyRequests();
      final saved = mine.firstWhere((r) => r.id == 'NEW1');
      expect(saved.reason, 'Trip');
      expect(saved.toDate, DateTime(2026, 12, 2));
      expect(saved.attachments.single.name, 'ticket.pdf');
    });

    test('approvals, read notifications and evaluation survive', () async {
      final storage = MemoryStorage();
      final first = AppServices.sample(storage: storage);
      await first.requests.reviewRequest('LA0', RequestStatus.approved);
      await first.notifications
          .markNotificationsRead((await first.notifications.fetchNotifications()).map((n) => n.id));
      await first.evaluation.saveEvaluation(const Evaluation(
        formId: 'EE-00237',
        ratings: {0: 4},
        explanations: {0: 'Good'},
        goals: [FutureGoal(area: 'Flutter')],
      ));

      final again = AppServices.sample(storage: storage);
      final team = await again.requests.fetchTeamRequests();
      expect(team.firstWhere((r) => r.id == 'LA0').status, RequestStatus.approved);
      expect((await again.notifications.fetchNotifications()).where((n) => !n.read), isEmpty);
      final e = await again.evaluation.fetchEvaluation();
      expect(e.ratings[0], 4);
      expect(e.goals.single.area, 'Flutter');
    });

    test('broken saved data falls back to samples instead of crashing', () async {
      final storage = MemoryStorage()..values['essdee_hr.requests'] = '{not json';
      final repo = AppServices.sample(storage: storage);
      final mine = await repo.requests.fetchMyRequests();
      expect(mine.any((r) => r.id == 'L101'), isTrue);
    });
  });

  group('Attachments on the request form', () {
    late FakeAttachmentPicker picker;
    late AppServices repo;
    late List<(String, Uint8List?)> opened;
    OpenFileError? openFails;
    Completer<void>? openGate; // holds the viewer "opening" until completed

    Future<void> openForm(WidgetTester tester, String location) async {
      tester.view.physicalSize = const Size(420, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      picker = FakeAttachmentPicker();
      repo = AppServices.sample();
      opened = [];
      openFails = null;
      openGate = null;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(repo),
          attachmentPickerProvider.overrideWithValue(picker),
          fileOpenerProvider.overrideWithValue((name, {bytes, path}) async {
            if (openFails != null) throw openFails!;
            opened.add((name, bytes));
            await openGate?.future;
          }),
        ],
        child: const MyApp(),
      ));
      AppRouter.router.go('/home');
      await tester.pumpAndSettle();
      AppRouter.router.push(location);
      await tester.pumpAndSettle();
    }

    testWidgets('attach, skip duplicates and big files, remove, save',
        (tester) async {
      await openForm(tester, '/request/M101');
      expect(find.text('No attachments'), findsOneWidget);

      picker.next = const [
        Attachment(name: 'punch.png', sizeBytes: 3000),
        Attachment(name: 'letter.pdf', sizeBytes: 1536 * 1024),
        Attachment(name: 'huge.pdf', sizeBytes: 20 * 1024 * 1024),
      ];
      await tester.tap(find.text('Attach images or documents'));
      await tester.pumpAndSettle();

      expect(find.text('punch.png'), findsOneWidget);
      expect(find.text('3 KB'), findsOneWidget);
      expect(find.text('1.5 MB'), findsOneWidget);
      expect(find.text('huge.pdf'), findsNothing);
      expect(find.text('huge.pdf: larger than 10 MB, not attached.'), findsOneWidget);

      picker.next = const [Attachment(name: 'punch.png', sizeBytes: 3000)];
      await tester.tap(find.text('Attach images or documents'));
      await tester.pumpAndSettle();
      expect(find.text('punch.png'), findsOneWidget);

      await tester.tap(find.byTooltip('Remove').last);
      await tester.pump();
      expect(find.text('letter.pdf'), findsNothing);

      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      // Widget tests use fake time; real async work must go through runAsync.
      final mine = await tester.runAsync(repo.requests.fetchMyRequests);
      final saved = mine!.firstWhere((r) => r.id == 'M101');
      expect(saved.attachments.map((a) => a.name), ['punch.png']);
    });

    testWidgets('tapping an attachment opens it to check it', (tester) async {
      await openForm(tester, '/request/new/leave');
      picker.next = [Attachment(name: 'medical.pdf', sizeBytes: 3, bytes: Uint8List.fromList([1, 2, 3]))];
      await tester.tap(find.text('Attach images or documents'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('medical.pdf'));
      await tester.pumpAndSettle();

      expect(opened.single.$1, 'medical.pdf');
      expect(opened.single.$2, [1, 2, 3]);
    });

    testWidgets('a second tap while the file is opening does not open it twice', (tester) async {
      await openForm(tester, '/request/new/leave');
      picker.next = [Attachment(name: 'medical.pdf', sizeBytes: 3, bytes: Uint8List.fromList([1, 2, 3]))];
      await tester.tap(find.text('Attach images or documents'));
      await tester.pumpAndSettle();
      openGate = Completer();

      await tester.tap(find.text('medical.pdf'));
      await tester.tap(find.text('medical.pdf'));
      await tester.pump();
      expect(opened, hasLength(1));

      openGate!.complete();
      await tester.pumpAndSettle();
      await tester.tap(find.text('medical.pdf')); // free again once it opened
      await tester.pumpAndSettle();
      expect(opened, hasLength(2));
    });

    testWidgets('when the phone cannot open a file, the reason is shown', (tester) async {
      await openForm(tester, '/request/new/leave');
      picker.next = [Attachment(name: 'report.docx', sizeBytes: 3, bytes: Uint8List.fromList([1, 2, 3]))];
      await tester.tap(find.text('Attach images or documents'));
      await tester.pumpAndSettle();
      openFails = const OpenFileError('No app on this phone can open report.docx.');

      await tester.tap(find.text('report.docx'));
      await tester.pump();

      expect(find.text('No app on this phone can open report.docx.'), findsOneWidget);
    });

    testWidgets('cancelling the file chooser changes nothing', (tester) async {
      await openForm(tester, '/request/new/leave');
      await tester.tap(find.text('Attach images or documents'));
      await tester.pumpAndSettle();
      expect(find.text('No attachments'), findsOneWidget);
    });

    testWidgets('locked request shows attachments but no attach/remove',
        (tester) async {
      await openForm(tester, '/request/LR1');
      expect(find.text('Attach images or documents'), findsNothing);
      expect(find.byTooltip('Remove'), findsNothing);
    });
  });

  testWidgets('Save again after a failed upload reuses the same request id', (tester) async {
    tester.view.physicalSize = const Size(420, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final requests = _FailingUploadRequests();
    await tester.pumpWidget(ProviderScope(
      overrides: [requestServiceProvider.overrideWithValue(requests)],
      child: const MyApp(),
    ));
    AppRouter.router.go('/home');
    await tester.pumpAndSettle();
    AppRouter.router.push('/request/new/leave');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Select leave type'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Casual Leave').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('dd/mm/yyyy').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Trip');

    await tester.tap(find.text('Save request'));
    await tester.pumpAndSettle();
    expect(find.textContaining('could not be uploaded'), findsOneWidget);
    await tester.tap(find.text('Save request'));
    await tester.pumpAndSettle();

    expect(requests.savedIds, hasLength(2));
    expect(requests.savedIds.toSet(), hasLength(1));
  });
}
