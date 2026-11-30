import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '../../services/services.dart';
import 'service_providers.dart';

/// Server build: the review demo login switches every service to the
/// offline sample data, and logout switches back. Both sets share [auth].
List<Override> serverOverrides({
  required ReviewDemoAuthService auth,
  required AppServices server,
  required AppServices demo,
  required ValueListenable<bool> isServerOffline,
}) {
  final sampleIsOnline = ValueNotifier(false);
  final serverServices = server.withAuth(auth);
  final demoServices = demo.withAuth(auth);
  T pick<T>(Ref ref, T demoValue, T serverValue) {
    void rebuild() => ref.invalidateSelf();
    auth.isActive.addListener(rebuild);
    ref.onDispose(() => auth.isActive.removeListener(rebuild));
    return auth.isActive.value ? demoValue : serverValue;
  }

  return [
    appServicesProvider.overrideWith((ref) => pick(ref, demoServices, serverServices)),
    isOfflineProvider.overrideWith((ref) => pick(ref, sampleIsOnline, isServerOffline)),
  ];
}
