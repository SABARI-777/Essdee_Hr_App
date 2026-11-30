import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:essdee_hr/providers/core/session_actions.dart';
import 'package:essdee_hr/providers/employee/employee_providers.dart';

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
}
