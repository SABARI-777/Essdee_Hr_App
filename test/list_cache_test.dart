import 'package:essdee_hr/models/hr_request.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/providers/requests/request_providers.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingRequests extends SampleRequestService {
  _CountingRequests() : super(SampleData());

  final myCalls = <RequestCategory?>[];

  @override
  Future<List<HrRequest>> fetchMyRequests({RequestCategory? category}) {
    myCalls.add(category);
    return super.fetchMyRequests(category: category);
  }
}

void main() {
  testWidgets('a category loads alone and is kept for 5 minutes after its screen closes', (tester) async {
    final requests = _CountingRequests();
    final container = ProviderContainer(overrides: [requestServiceProvider.overrideWithValue(requests)]);
    addTearDown(container.dispose);

    Future<List<HrRequest>> openPermissions() async {
      final screen = container.listen(myRequestsProvider(RequestCategory.permission), (_, _) {});
      await tester.pump(const Duration(seconds: 2));
      final shown = screen.read().requireValue;
      screen.close();
      await tester.pump();
      return shown;
    }

    final first = await openPermissions();
    expect(requests.myCalls, [RequestCategory.permission]);
    expect(first.every((r) => r.category == RequestCategory.permission), isTrue);

    await tester.pump(const Duration(minutes: 4));
    await openPermissions();
    expect(requests.myCalls, [RequestCategory.permission], reason: 'still cached');

    await tester.pump(const Duration(minutes: 2)); // 6 since it loaded, 2 since the screen closed
    await openPermissions();
    expect(requests.myCalls, [RequestCategory.permission], reason: 'counted from the last close');

    await tester.pump(const Duration(minutes: 6));
    await openPermissions();
    expect(requests.myCalls, [RequestCategory.permission, RequestCategory.permission], reason: 'cache expired');
  });
}
