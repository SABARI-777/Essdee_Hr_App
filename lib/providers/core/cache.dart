import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How long a loaded list is reused before it is fetched again.
const listCacheDuration = Duration(minutes: 5);

extension CacheFor on Ref {
  /// Keeps this auto-dispose provider's data for [duration] after it loads.
  /// Then it is dropped if no screen shows it, or refetched when one does.
  void cacheFor(Duration duration) {
    final link = keepAlive();
    final timer = Timer(duration, () {
      link.close();
      invalidateSelf();
    });
    onDispose(timer.cancel);
  }
}
