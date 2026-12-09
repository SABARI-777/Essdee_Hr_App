import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How long a loaded list is reused before it is fetched again.
const listCacheDuration = Duration(minutes: 5);

extension CacheFor on Ref {
  /// Runs [load] and keeps this auto-dispose provider's data for [duration] after it loads.
  /// Then it is dropped if no screen shows it, or refetched when one does. A failed load is
  /// not kept: the next screen that shows it tries again at once.
  Future<T> cacheFor<T>(Duration duration, Future<T> Function() load) async {
    final link = keepAlive();
    final timer = Timer(duration, () {
      link.close();
      invalidateSelf();
    });
    onDispose(timer.cancel);
    try {
      return await load();
    } catch (_) {
      link.close();
      rethrow;
    }
  }
}
