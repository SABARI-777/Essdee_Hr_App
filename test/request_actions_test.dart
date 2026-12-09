import 'package:essdee_hr/models/models.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/providers/notifications/notification_providers.dart';
import 'package:essdee_hr/providers/requests/request_providers.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Counts the list loads, each 3 server calls on Frappe (pending, finished, attachments).
class _CountingRequests extends SampleRequestService {
  final loads = <String>[];
  _CountingRequests(super.data);

  @override
  Future<List<HrRequest>> fetchMyRequests({RequestCategory? category}) {
    loads.add('my ${category?.name}');
    return super.fetchMyRequests(category: category);
  }

  @override
  Future<List<HrRequest>> fetchTeamRequests({RequestCategory? category}) {
    loads.add('team ${category?.name}');
    return super.fetchTeamRequests(category: category);
  }
}

class _RecordingNotifications extends SampleNotificationService {
  final List<String> marked = [];
  _RecordingNotifications(super.data);

  @override
  Future<void> markNotificationRead(String id) async {
    marked.add(id);
    await super.markNotificationRead(id);
  }
}

void main() {
  testWidgets('reviewing a request marks its approval notification read', (tester) async {
    final data = SampleData();
    final requests = SampleRequestService(data);
    final notifications = _RecordingNotifications(data);
    late WidgetRef widgetRef;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        requestServiceProvider.overrideWithValue(requests),
        notificationServiceProvider.overrideWithValue(notifications),
      ],
      child: Consumer(builder: (context, ref, _) {
        widgetRef = ref;
        return const SizedBox();
      }),
    ));

    final request = (await tester.runAsync(requests.fetchTeamRequests))!.singleWhere((r) => r.id == 'LA0');
    await tester.runAsync(() => RequestActions(widgetRef).reviewRequest(request, RequestStatus.approved));

    expect(notifications.marked, ['approval:LA0']);
    final team = (await tester.runAsync(requests.fetchTeamRequests))!;
    expect(team.singleWhere((r) => r.id == 'LA0').status, RequestStatus.approved);
  });

  testWidgets('deleting a draft removes it from my requests', (tester) async {
    final data = SampleData();
    final requests = SampleRequestService(data);
    late WidgetRef widgetRef;
    await tester.pumpWidget(ProviderScope(
      overrides: [requestServiceProvider.overrideWithValue(requests)],
      child: Consumer(builder: (context, ref, _) {
        widgetRef = ref;
        return const SizedBox();
      }),
    ));

    final draft = (await tester.runAsync(requests.fetchMyRequests))!
        .firstWhere((r) => r.status == RequestStatus.pending);
    await tester.runAsync(() => RequestActions(widgetRef).deleteRequest(draft));

    final mine = (await tester.runAsync(requests.fetchMyRequests))!;
    expect(mine.where((r) => r.id == draft.id), isEmpty);
  });

  testWidgets('an approve reloads only the team list of that category, not every list', (tester) async {
    final data = SampleData();
    final requests = _CountingRequests(data);
    late WidgetRef widgetRef;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        requestServiceProvider.overrideWithValue(requests),
        notificationServiceProvider.overrideWithValue(SampleNotificationService(data)),
      ],
      child: Consumer(builder: (context, ref, _) {
        widgetRef = ref;
        ref.watch(notificationsProvider); // like the app: the badge keeps every list loaded
        return const SizedBox();
      }),
    ));
    // The sample services wait on the test's clock, so move it on instead of waiting.
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
    }

    await settle();
    expect(requests.loads, hasLength(8));
    requests.loads.clear();

    final request = data.requests.singleWhere((r) => r.id == 'LA0');
    final review = RequestActions(widgetRef).reviewRequest(request, RequestStatus.approved);
    await settle();
    await review;
    await settle();

    expect(requests.loads, ['team ${request.category.name}']);
    expect(widgetRef.read(notificationsProvider).hasValue, isTrue);
  });
}
