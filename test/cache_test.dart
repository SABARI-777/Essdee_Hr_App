import 'package:essdee_hr/providers/core/cache.dart';
import 'package:essdee_hr/providers/core/service_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late int calls;
  late bool fail;
  late FutureProvider<int> provider;

  setUp(() {
    calls = 0;
    fail = false;
    provider = FutureProvider.autoDispose<int>((ref) => ref.cacheFor(listCacheDuration, () async {
          calls++;
          if (fail) throw Exception('offline');
          return calls;
        }));
  });

  /// Shows the provider on a screen until the result arrives, then leaves the screen.
  Future<AsyncValue<int>> showOnce(ProviderContainer container) async {
    final subscription = container.listen(provider, (_, _) {});
    try {
      await container.read(provider.future);
    } catch (_) {}
    final value = subscription.read();
    subscription.close();
    await container.pump();
    return value;
  }

  test('a loaded value is reused by the next screen', () async {
    final container = ProviderContainer(retry: noProviderRetry);
    addTearDown(container.dispose);

    expect((await showOnce(container)).value, 1);
    expect((await showOnce(container)).value, 1);
    expect(calls, 1);
  });

  test('a failed load is not kept: the next screen tries again at once', () async {
    final container = ProviderContainer(retry: noProviderRetry);
    addTearDown(container.dispose);

    fail = true;
    expect((await showOnce(container)).hasError, isTrue);
    fail = false;
    expect((await showOnce(container)).value, 2);
    expect(calls, 2);
  });
}
