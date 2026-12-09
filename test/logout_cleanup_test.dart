import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/providers/core/session_actions.dart';
import 'package:essdee_hr/providers/employee/employee_providers.dart';
import 'package:essdee_hr/utils/open_file/open_file.dart';

class _OfflineAuth extends SampleAuthService {
  @override
  Future<void> logout() async => throw const ApiException('No internet', kind: ApiErrorKind.noInternet);
}

class _CountingEmployee extends SampleEmployeeService {
  _CountingEmployee() : super(SampleData());

  int cleared = 0;
  int leaveTypeLoads = 0;

  @override
  void clearSession() {
    cleared++;
    super.clearSession();
  }

  @override
  Future<List<String>> fetchLeaveTypes() async => ['Casual Leave ${++leaveTypeLoads}'];
}

void main() {
  testWidgets('logout clears the user data even when the server call fails', (tester) async {
    final repository = _CountingEmployee();
    late WidgetRef widgetRef;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        employeeServiceProvider.overrideWithValue(repository),
        authServiceProvider.overrideWithValue(_OfflineAuth()),
      ],
      child: MaterialApp(
        home: Consumer(builder: (context, ref, _) {
          widgetRef = ref;
          return Text(ref.watch(leaveTypesProvider).value?.single ?? '');
        }),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Casual Leave 1'), findsOneWidget);

    await expectLater(SessionActions(widgetRef).logOut(), throwsA(isA<ApiException>()));
    await tester.pumpAndSettle();

    expect(repository.cleared, 1);
    expect(find.text('Casual Leave 2'), findsOneWidget); // the old user's list was dropped
  });

  test('a session the server ended gets the same cleanup as a logout', () async {
    final repository = _CountingEmployee();
    var pushStops = 0;
    final container = ProviderContainer(overrides: [
      employeeServiceProvider.overrideWithValue(repository),
      pushServiceProvider.overrideWithValue(_CountingPush(() => pushStops++)),
    ]);
    addTearDown(container.dispose);
    expect(await container.read(leaveTypesProvider.future), ['Casual Leave 1']);

    await SessionActions.of(container).endSession();

    expect(pushStops, 1);
    expect(repository.cleared, 1);
    expect(await container.read(leaveTypesProvider.future), ['Casual Leave 2']);
  });

  test('a server file name can only name a file inside the attachments folder', () {
    expect(safeFileName('../../shared_prefs/x.xml'), 'x.xml');
    expect(safeFileName(r'C:\Users\a\b.pdf'), 'b.pdf');
    expect(safeFileName('re:port?.pdf'), 're_port_.pdf');
    expect(safeFileName('..'), 'attachment');
  });
}

class _CountingPush extends NoPushService {
  final void Function() onStop;
  const _CountingPush(this.onStop);

  @override
  Future<void> stop() async => onStop();
}
