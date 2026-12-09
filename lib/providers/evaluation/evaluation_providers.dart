import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/evaluation.dart';
import '../core/cache.dart';
import '../core/service_providers.dart';
import '../notifications/notification_providers.dart';

final evaluationProvider = FutureProvider.autoDispose<Evaluation>((ref) {
  final service = ref.watch(evaluationServiceProvider);
  return ref.cacheFor(listCacheDuration, service.fetchEvaluation);
});

class EvaluationActions {
  final WidgetRef ref;
  const EvaluationActions(this.ref);

  Future<void> saveEvaluation(Evaluation evaluation) async {
    await ref.read(evaluationServiceProvider).saveEvaluation(evaluation);
    ref.invalidate(evaluationProvider);
    refreshNotifications(ref.invalidate); // a submitted form leaves the list
  }
}
