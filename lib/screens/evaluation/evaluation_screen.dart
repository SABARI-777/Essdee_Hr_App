import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../models/evaluation.dart';
import '../../providers/hr_providers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/common.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/status_badge.dart';

/// Evaluation tab: "Your Evaluations" with one card per form (HTML: evalTab).
class EvaluationScreen extends ConsumerWidget {
  const EvaluationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final evaluation = ref.watch(evaluationProvider);
    final me = ref.watch(currentEmployeeProvider).value;

    return AsyncBody(
      value: evaluation,
      onRetry: () => ref.invalidate(evaluationProvider),
      onRefresh: () => ref.refresh(evaluationProvider.future),
      errorText: "Couldn't load evaluations",
      builder: (e) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(10),
        children: [
          const SectionTitle('Your Evaluations'),
          const SizedBox(height: 6),
          // formId is empty when HR hasn't assigned a form to me yet.
          if (e.formId.isEmpty)
            const EmptyStateCard(message: 'No evaluation form assigned yet')
          else
            AppCard(
              padding: const EdgeInsets.all(14),
              onTap: () => context.push('/evaluation/form'),
              child: Row(
                children: [
                  const Icon(
                    Icons.fact_check_outlined,
                    size: 24,
                    color: AppColors.mid,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          me?.name ?? '',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Evaluation Form · ${e.formId}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusBadge.custom(
                    label: e.status.label,
                    color: e.status == EvaluationStatus.submitted
                        ? AppColors.ok
                        : AppColors.muted,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
