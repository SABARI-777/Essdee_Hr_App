import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../models/evaluation.dart';
import '../../providers/hr_actions.dart';
import '../../providers/hr_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/sub_page_scaffold.dart';
import 'widgets/goal_dialogs.dart';

/// Loads the saved evaluation, then shows the editable form.
class EvaluationFormScreen extends ConsumerWidget {
  const EvaluationFormScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(evaluationProvider);
    final value = async.value;
    if (value == null) {
      return SubPageScaffold(
        title: 'Self Evaluation',
        body: AsyncBody(
          value: async,
          onRetry: () => ref.invalidate(evaluationProvider),
          builder: (_) => const SizedBox(),
        ),
      );
    }
    // key: rebuild the form state when the saved status changes (submit).
    return _EvaluationForm(key: ValueKey(value.status), initial: value);
  }
}

class _EvaluationForm extends ConsumerStatefulWidget {
  final Evaluation initial;

  const _EvaluationForm({super.key, required this.initial});

  @override
  ConsumerState<_EvaluationForm> createState() => _EvaluationFormState();
}

class _EvaluationFormState extends ConsumerState<_EvaluationForm> {
  late final Map<int, int> _ratings = {...widget.initial.ratings};
  late final List<TextEditingController> _explanations = [
    for (var i = 0; i < evaluationTopics.length; i++)
      TextEditingController(text: widget.initial.explanations[i] ?? ''),
  ];
  late final _strengths = TextEditingController(text: widget.initial.keyStrengths);
  late final _improvements =
      TextEditingController(text: widget.initial.areasOfImprovement);
  late final _feedback = TextEditingController(text: widget.initial.feedback);
  late final List<GoalAchievement> _achievements = [...widget.initial.achievements];
  late final List<FutureGoal> _goals = [...widget.initial.goals];
  bool _busy = false;

  bool get _locked => widget.initial.isSubmitted;

  @override
  void dispose() {
    for (final c in [..._explanations, _strengths, _improvements, _feedback]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Current form values as an Evaluation object.
  Evaluation _collect(EvaluationStatus status) => Evaluation(
        formId: widget.initial.formId,
        status: status,
        ratings: _ratings,
        explanations: {
          for (var i = 0; i < _explanations.length; i++) i: _explanations[i].text,
        },
        keyStrengths: _strengths.text,
        areasOfImprovement: _improvements.text,
        feedback: _feedback.text,
        achievements: _achievements,
        goals: _goals,
      );

  Future<void> _saveDraft() async {
    setState(() => _busy = true);
    await HrActions(ref).saveEvaluation(_collect(EvaluationStatus.draft));
    if (!mounted) return;
    setState(() => _busy = false);
    showMessage(context, 'Evaluation draft saved.');
  }

  Future<void> _submit() async {
    final draft = _collect(EvaluationStatus.draft);
    final missing = draft.firstIncompleteTopic;
    if (missing != null) {
      await showNotice(
        context,
        'Complete your evaluation',
        'Add a rating and explanation to section ${missing + 1}: '
            '${evaluationTopics[missing].$1}.',
      );
      return;
    }
    final ok = await showConfirm(
      context,
      'Submit evaluation?',
      'After submitting you can no longer edit it.',
    );
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    await HrActions(ref).saveEvaluation(_collect(EvaluationStatus.submitted));
    messenger.showSnackBar(const SnackBar(content: Text('Evaluation submitted.')));
  }

  Future<void> _editAchievement([int? index]) async {
    final result = await showDialog<GoalAchievement>(
      context: context,
      builder: (_) => GoalAchievementDialog(
        initial: index == null ? null : _achievements[index],
      ),
    );
    if (result == null) return;
    setState(() => index == null
        ? _achievements.add(result)
        : _achievements[index] = result);
  }

  Future<void> _editGoal([int? index]) async {
    final result = await showDialog<FutureGoal>(
      context: context,
      builder: (_) => FutureGoalDialog(initial: index == null ? null : _goals[index]),
    );
    if (result == null) return;
    setState(() => index == null ? _goals.add(result) : _goals[index] = result);
  }

  @override
  Widget build(BuildContext context) {
    return SubPageScaffold(
      title: 'Self Evaluation',
      bottomButtons: _locked
          ? [
              Center(
                child: StatusBadge.custom(label: 'Submitted', color: AppColors.ok),
              ),
            ]
          : [
              SecondaryButton(label: 'Save draft', onPressed: _busy ? null : _saveDraft),
              PrimaryButton(label: 'Submit', busy: _busy, onPressed: _submit),
            ],
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          for (final (i, topic) in evaluationTopics.indexed)
            FormSectionCard(
              title: '${i + 1}. ${topic.$1}',
              children: [
                Text(topic.$2, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                const SizedBox(height: 8),
                const Text('Rating *', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                const SizedBox(height: 4),
                _RatingRow(
                  value: _ratings[i],
                  onChanged: _locked ? null : (n) => setState(() => _ratings[i] = n),
                ),
                const SizedBox(height: 8),
                TextAreaField(
                  label: 'Explanation',
                  controller: _explanations[i],
                  enabled: !_locked,
                  hint: 'Write your explanation…',
                ),
              ],
            ),
          FormSectionCard(children: [
            TextAreaField(
              label: 'Key Strengths',
              controller: _strengths,
              enabled: !_locked,
              required: false,
              hint: 'Write your key strengths…',
            ),
          ]),
          FormSectionCard(children: [
            TextAreaField(
              label: 'Areas of Improvement',
              controller: _improvements,
              enabled: !_locked,
              required: false,
              hint: 'Write your areas of improvement…',
            ),
          ]),
          _GoalListCard(
            title: 'Goal Achievements',
            locked: _locked,
            items: [for (final g in _achievements) (g.goal, g.summary)],
            onAdd: () => _editAchievement(),
            onEdit: _editAchievement,
            onDelete: (i) => setState(() => _achievements.removeAt(i)),
          ),
          _GoalListCard(
            title: 'Future Goals & Plans',
            locked: _locked,
            items: [for (final g in _goals) (g.area, g.summary)],
            onAdd: () => _editGoal(),
            onEdit: _editGoal,
            onDelete: (i) => setState(() => _goals.removeAt(i)),
          ),
          FormSectionCard(
            title: 'Feedback: Your Voice Matters',
            children: [
              TextAreaField(
                label: 'Feedback',
                controller: _feedback,
                enabled: !_locked,
                required: false,
                hint: 'Feedback for your manager or organisation…',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Buttons 1..5 (.rate in the HTML).
class _RatingRow extends StatelessWidget {
  final int? value;
  final ValueChanged<int>? onChanged;

  const _RatingRow({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      children: [
        for (var n = 1; n <= 5; n++)
          SizedBox(
            width: 38,
            height: 38,
            child: Material(
              color: value == n ? AppColors.accent : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: value == n ? AppColors.accent : AppColors.line),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onChanged == null ? null : () => onChanged!(n),
                child: Center(
                  child: Text(
                    '$n',
                    style: TextStyle(color: value == n ? Colors.white : AppColors.ink),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Card with a list of (title, summary) rows + Add / Edit / Delete.
class _GoalListCard extends StatelessWidget {
  final String title;
  final bool locked;
  final List<(String, String)> items;
  final VoidCallback onAdd;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onDelete;

  const _GoalListCard({
    required this.title,
    required this.locked,
    required this.items,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return FormSectionCard(
      title: title,
      titleTrailing: locked ? null : LinkButton('+ Add', onPressed: onAdd),
      children: [
        if (items.isEmpty)
          const Text('No entries added.', style: TextStyle(fontSize: 12, color: AppColors.muted))
        else
          for (final (i, (name, summary)) in items.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                border: i < items.length - 1
                    ? const Border(bottom: BorderSide(color: AppColors.line))
                    : null,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: const TextStyle(fontSize: 14)),
                        if (summary.isNotEmpty)
                          Text(summary,
                              style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  if (!locked) ...[
                    LinkButton('Edit', onPressed: () => onEdit(i)),
                    LinkButton('Delete', onPressed: () => onDelete(i)),
                  ],
                ],
              ),
            ),
      ],
    );
  }
}
