import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How long loaded data is kept after the last screen showing it closes.
const listCacheDuration = Duration(minutes: 5);

extension CacheFor on Ref {
  /// Runs [load] and keeps this auto-dispose provider's data while a screen shows it, and for
  /// [duration] after the last one closes, so coming back shows it at once. It is not reloaded
  /// while shown: pushes, pull to refresh and coming back to the app do that. A failed load is
  /// not kept: the next screen that shows it tries again at once.
  Future<T> cacheFor<T>(Duration duration, Future<T> Function() load) async {
    final link = keepAlive();
    // Also started now, for data read once without a screen listening.
    var timer = Timer(duration, link.close);
    onCancel(() {
      timer.cancel();
      timer = Timer(duration, link.close);
    });
    onResume(() => timer.cancel());
    onDispose(() => timer.cancel());
    try {
      return await load();
    } catch (_) {
      link.close();
      rethrow;
    }
  }
}
