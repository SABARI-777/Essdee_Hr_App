import 'dart:convert';

import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/core/routes/app_router.dart';
import 'package:essdee_hr/data/hr_repository.dart';
import 'package:essdee_hr/data/hr_storage.dart';
import 'package:essdee_hr/models/evaluation.dart';
import 'package:essdee_hr/models/hr_request.dart';
import 'package:essdee_hr/providers/device_providers.dart';
import 'package:essdee_hr/providers/hr_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;
import 'package:material_ui/material_ui.dart';

/// Fake file chooser: returns whatever the test puts in [next].
class FakeAttachmentPicker implements AttachmentPicker {
  List<Attachment> next = [];

  @override
  Future<List<Attachment>> pick() async => next;
}

void main() {
  group('Saving on the device', () {
    // These call the repository directly (no widgets) -> plain `test`.
    // Real time passes, so the fake 400 ms delay is real: keep tests few.

    test('a saved request is still there after a restart', () async {
      final storage = MemoryStorage();
      final first = HrRepository(storage: storage);
      await first.saveRequest(HrRequest(
        id: 'NEW1',
        category: RequestCategory.leave,
        employee: 'SABARI',
        type: 'Casual Leave',
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 2),
        reason: 'Trip',
        approver: 'PRIYA',
        attachments: const [Attachment(name: 'ticket.pdf', sizeBytes: 2048)],
      ));

      final afterRestart = HrRepository(storage: storage); // same storage
      final mine = await afterRestart.fetchMyRequests();
      final saved = mine.firstWhere((r) => r.id == 'NEW1');
      expect(saved.reason, 'Trip');
      expect(saved.toDate, DateTime(2026, 12, 2));
      expect(saved.attachments.single.name, 'ticket.pdf');
    });

    test('approvals, read notifications, photo and evaluation survive', () async {
      final storage = MemoryStorage();
      final first = HrRepository(storage: storage);
      await first.reviewRequest('LA0', RequestStatus.approved);
      await first.markAllNotificationsRead();
      await first.updateProfilePhoto(utf8.encode('photo-bytes'));
      await first.saveEvaluation(const Evaluation(
        formId: 'EE-00237',
        ratings: {0: 4},
        explanations: {0: 'Good'},
        goals: [FutureGoal(area: 'Flutter')],
      ));

      final again = HrRepository(storage: storage);
      final team = await again.fetchTeamRequests();
      expect(team.firstWhere((r) => r.id == 'LA0').status, RequestStatus.approved);
      expect(await again.fetchUnreadNotificationCount(), 0);
      expect(utf8.decode((await again.fetchCurrentEmployee()).photo!), 'photo-bytes');
      final e = await again.fetchEvaluation();
      expect(e.ratings[0], 4);
      expect(e.goals.single.area, 'Flutter');
    });

    test('broken saved data falls back to samples instead of crashing', () async {
      final storage = MemoryStorage()..values['essdee_hr.requests'] = '{not json';
      final repo = HrRepository(storage: storage);
      final mine = await repo.fetchMyRequests();
      expect(mine.any((r) => r.id == 'L101'), isTrue);
    });
  });

  group('Attachments on the request form', () {
    late FakeAttachmentPicker picker;
    late HrRepository repo;

    Future<void> openForm(WidgetTester tester, String location) async {
      tester.view.physicalSize = const Size(420, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      picker = FakeAttachmentPicker();
      repo = HrRepository();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          hrRepositoryProvider.overrideWithValue(repo),
          attachmentPickerProvider.overrideWithValue(picker),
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

      // Same file again -> not added twice.
      picker.next = const [Attachment(name: 'punch.png', sizeBytes: 3000)];
      await tester.tap(find.text('Attach images or documents'));
      await tester.pumpAndSettle();
      expect(find.text('punch.png'), findsOneWidget);

      await tester.tap(find.byTooltip('Remove').last); // remove letter.pdf
      await tester.pump();
      expect(find.text('letter.pdf'), findsNothing);

      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      // Widget tests use fake time; real async work must go through runAsync.
      final mine = await tester.runAsync(repo.fetchMyRequests);
      final saved = mine!.firstWhere((r) => r.id == 'M101');
      expect(saved.attachments.map((a) => a.name), ['punch.png']);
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
}
