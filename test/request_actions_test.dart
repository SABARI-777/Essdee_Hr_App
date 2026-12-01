import 'package:essdee_hr/models/models.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/providers/requests/request_providers.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

    await tester.runAsync(() => RequestActions(widgetRef).reviewRequest('LA0', RequestStatus.approved));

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
    await tester.runAsync(() => RequestActions(widgetRef).deleteRequest(draft.id));

    final mine = (await tester.runAsync(requests.fetchMyRequests))!;
    expect(mine.where((r) => r.id == draft.id), isEmpty);
  });
}
