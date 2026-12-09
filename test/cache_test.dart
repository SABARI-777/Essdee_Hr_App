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

  group('with a short cache time', () {
    const keep = Duration(milliseconds: 100);
    late FutureProvider<int> short;
    setUp(() => short = FutureProvider.autoDispose<int>((ref) => ref.cacheFor(keep, () async => ++calls)));

    test('a screen showing it longer than the cache time does not reload it', () async {
      final container = ProviderContainer(retry: noProviderRetry);
      addTearDown(container.dispose);
      final screen = container.listen(short, (_, _) {});
      await container.read(short.future);

      await Future<void>.delayed(keep * 3);
      await container.pump();
      expect(screen.read().value, 1);
      expect(calls, 1);
    });

    test('after leaving: kept for the cache time, then dropped and loaded again', () async {
      final container = ProviderContainer(retry: noProviderRetry);
      addTearDown(container.dispose);
      Future<int> visit() async {
        final screen = container.listen(short, (_, _) {});
        final value = await container.read(short.future);
        screen.close();
        await container.pump();
        return value;
      }

      expect(await visit(), 1);
      await Future<void>.delayed(keep ~/ 3);
      expect(await visit(), 1); // back soon: no reload

      await Future<void>.delayed(keep * 2);
      await container.pump();
      expect(await visit(), 2); // back later: loaded again
    });
  });
}

