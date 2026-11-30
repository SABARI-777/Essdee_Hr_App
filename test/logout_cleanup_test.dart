import 'package:essdee_hr/data/api/api_client.dart';
import 'package:essdee_hr/data/auth_repository.dart';
import 'package:essdee_hr/data/hr_repository.dart';
import 'package:essdee_hr/providers/hr_actions.dart';
import 'package:essdee_hr/providers/hr_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _OfflineAuth extends AuthRepository {
  @override
  Future<void> logout() async => throw const ApiException('No internet', kind: ApiErrorKind.noInternet);
}

class _CountingRepository extends HrRepository {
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
    final repository = _CountingRepository();
    late WidgetRef widgetRef;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        hrRepositoryProvider.overrideWithValue(repository),
        authRepositoryProvider.overrideWithValue(_OfflineAuth()),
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

    await expectLater(HrActions(widgetRef).logOut(), throwsA(isA<ApiException>()));
    await tester.pumpAndSettle();

    expect(repository.cleared, 1);
    expect(find.text('Casual Leave 2'), findsOneWidget); // the old user's list was dropped
  });
}
