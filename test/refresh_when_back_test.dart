import 'package:essdee_hr/models/models.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/providers/requests/request_providers.dart';
import 'package:essdee_hr/screens/shell/refresh_when_back.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _CountingRequests extends SampleRequestService {
  int loads = 0;
  _CountingRequests() : super(SampleData());

  @override
  Future<List<HrRequest>> fetchMyRequests({RequestCategory? category}) {
    loads++;
    return super.fetchMyRequests(category: category);
  }
}

void main() {
  Future<_CountingRequests> showListIn(WidgetTester tester, Duration after) async {
    final requests = _CountingRequests();
    await tester.pumpWidget(ProviderScope(
      overrides: [requestServiceProvider.overrideWithValue(requests)],
      child: RefreshWhenBack(
        after: after,
        child: Consumer(builder: (context, ref, _) {
          ref.watch(myRequestsProvider(RequestCategory.leave));
          return const SizedBox();
        }),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    return requests;
  }

  Future<void> leaveAndComeBack(WidgetTester tester) async {
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused,
        AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('back after a long time in the background: the shown list reloads', (tester) async {
    final requests = await showListIn(tester, Duration.zero);
    expect(requests.loads, 1);

    await leaveAndComeBack(tester);
    expect(requests.loads, 2);
  });

  testWidgets('back after a short time: nothing reloads', (tester) async {
    final requests = await showListIn(tester, const Duration(hours: 1));

    await leaveAndComeBack(tester);
    expect(requests.loads, 1);
  });
}
