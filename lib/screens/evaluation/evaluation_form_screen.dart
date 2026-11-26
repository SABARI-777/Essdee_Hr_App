import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../data/api/api_client.dart';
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
  late final _strengths = TextEditingController(
    text: widget.initial.keyStrengths,
  );
  late final _improvements = TextEditingController(
    text: widget.initial.areasOfImprovement,
  );
  late final _feedback = TextEditingController(text: widget.initial.feedback);
  late final List<GoalAchievement> _achievements = [
    ...widget.initial.achievements,
  ];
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
    if (await _save(EvaluationStatus.draft) && mounted) {
      showMessage(context, 'Evaluation draft saved.');
    }
  }

  /// Sends the form; on failure shows the server's message and unlocks the buttons.
  Future<bool> _save(EvaluationStatus status) async {
    setState(() => _busy = true);
    try {
      await HrActions(ref).saveEvaluation(_collect(status));
      return true;
    } catch (e) {
      if (mounted) {
        showMessage(
          context,
          e is ApiException
              ? e.message
              : "Couldn't save the evaluation. Try again.",
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
    if (await _save(EvaluationStatus.submitted)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Evaluation submitted.')),
      );
    }
  }

  Future<void> _editAchievement([int? index]) async {
    final result = await showDialog<GoalAchievement>(
      context: context,
      builder: (_) => GoalAchievementDialog(
        initial: index == null ? null : _achievements[index],
      ),
    );
    if (result == null) return;
    setState(
      () => index == null
          ? _achievements.add(result)
          : _achievements[index] = result,
    );
  }

  Future<void> _deleteAchievement(int index) async {
    final item = _achievements[index];
    final ok = await showConfirm(
      context,
      'Delete goal achievement?',
      'Remove "${item.goal}" from your goal achievements? This cannot be undone.',
    );
    if (!ok || !mounted) return;
    setState(() => _achievements.removeAt(index));
    showMessage(context, 'Goal achievement removed.');
  }

  Future<void> _editGoal([int? index]) async {
    final result = await showDialog<FutureGoal>(
      context: context,
      builder: (_) =>
          FutureGoalDialog(initial: index == null ? null : _goals[index]),
    );
    if (result == null) return;
    setState(() => index == null ? _goals.add(result) : _goals[index] = result);
  }

  Future<void> _deleteGoal(int index) async {
    final item = _goals[index];
    final ok = await showConfirm(
      context,
      'Delete future goal?',
      'Remove "${item.area}" from your future goals & plans? This cannot be undone.',
    );
    if (!ok || !mounted) return;
    setState(() => _goals.removeAt(index));
    showMessage(context, 'Future goal removed.');
  }

  @override
  Widget build(BuildContext context) {
    return SubPageScaffold(
      title: 'Self Evaluation',
      bottomButtons: _locked
          ? [
              Center(
                child: StatusBadge.custom(
                  label: 'Submitted',
                  color: AppColors.ok,
                ),
              ),
            ]
          : [
              SecondaryButton(
                label: 'Save draft',
                onPressed: _busy ? null : _saveDraft,
              ),
              PrimaryButton(label: 'Submit', busy: _busy, onPressed: _submit),
            ],
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          for (final (i, topic) in evaluationTopics.indexed)
            FormSectionCard(
              title: '${i + 1}. ${topic.$1}',
              children: [
                Text(
                  topic.$2,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Rating *',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                const SizedBox(height: 4),
                _RatingRow(
                  value: _ratings[i],
                  onChanged: _locked
                      ? null
                      : (n) => setState(() => _ratings[i] = n),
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
          FormSectionCard(
            children: [
              TextAreaField(
                label: 'Key Strengths',
                controller: _strengths,
                enabled: !_locked,
                required: false,
                hint: 'Write your key strengths…',
              ),
            ],
          ),
          FormSectionCard(
            children: [
              TextAreaField(
                label: 'Areas of Improvement',
                controller: _improvements,
                enabled: !_locked,
                required: false,
                hint: 'Write your areas of improvement…',
              ),
            ],
          ),
          _ThreeColumnGoalTableCard(
            title: 'Goal Achievements',
            headers: const ['Goal', 'Target', 'Achievement'],
            locked: _locked,
            rows: [
              for (final g in _achievements) [g.goal, g.target, g.achievement],
            ],
            addTooltip: 'Add goal achievement',
            onAdd: () => _editAchievement(),
            onEdit: _editAchievement,
            onDelete: _deleteAchievement,
          ),
          _ThreeColumnGoalTableCard(
            title: 'Future Goals & Plans',
            headers: const ['Goal Area', 'Description', 'Target'],
            locked: _locked,
            rows: [
              for (final g in _goals) [g.area, g.description, g.target],
            ],
            addTooltip: 'Add future goal',
            onAdd: () => _editGoal(),
            onEdit: _editGoal,
            onDelete: _deleteGoal,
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

/// Star rating (1..5); filled stars get a deeper gold as the rating rises.
class _RatingRow extends StatelessWidget {
  final int? value;
  final ValueChanged<int>? onChanged;

  const _RatingRow({required this.value, required this.onChanged});

  static const _goldShades = [
    Color.fromARGB(255, 254, 250, 141),
    Color.fromARGB(255, 252, 245, 116),
    Color.fromARGB(255, 252, 239, 58),
    Color.fromARGB(255, 251, 240, 32),
    Color.fromARGB(255, 242, 255, 0),
  ];

  @override
  Widget build(BuildContext context) {
    final rating = value ?? 0;
    final activeColor = rating > 0 ? _goldShades[rating - 1] : null;
    return Row(
      children: [
        for (var n = 1; n <= 5; n++)
          Tooltip(
            message: 'Rate $n',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onChanged == null ? null : () => onChanged!(n),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  n <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 32,
                  color: n <= rating ? activeColor : AppColors.muted,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Clean 3-column table with soft borders, subtle zebra rows, and icon actions.
class _ThreeColumnGoalTableCard extends StatelessWidget {
  final String title;
  final List<String> headers;
  final bool locked;
  final List<List<String>> rows;
  final String addTooltip;
  final VoidCallback onAdd;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onDelete;

  const _ThreeColumnGoalTableCard({
    required this.title,
    required this.headers,
    required this.locked,
    required this.rows,
    required this.addTooltip,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return FormSectionCard(
      title: title,
      titleTrailing: locked
          ? null
          : IconButton.filledTonal(
              tooltip: addTooltip,
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded, size: 20),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.soft,
                foregroundColor: AppColors.accent,
                minimumSize: const Size(32, 32),
                fixedSize: const Size(32, 32),
                padding: EdgeInsets.zero,
              ),
            ),
      children: [
        if (rows.isEmpty)
          const Text(
            'No entries added.',
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          )
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.line),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Table(
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                border: const TableBorder(
                  horizontalInside: BorderSide(color: AppColors.line, width: 1),
                  verticalInside: BorderSide(color: AppColors.line, width: 0.6),
                ),
                columnWidths: {
                  0: const FlexColumnWidth(1.1),
                  1: const FlexColumnWidth(1.2),
                  2: const FlexColumnWidth(1.1),
                  if (!locked) 3: const FixedColumnWidth(68),
                },
                children: [
                  TableRow(
                    decoration: const BoxDecoration(color: AppColors.soft),
                    children: [
                      for (final h in headers)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 8,
                          ),
                          child: Text(
                            h,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      if (!locked)
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 4,
                          ),
                          child: Text(
                            'Actions',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  for (var i = 0; i < rows.length; i++)
                    TableRow(
                      decoration: BoxDecoration(
                        color: i.isEven
                            ? Colors.white
                            : AppColors.field,
                      ),
                      children: [
                        for (final cell in rows[i])
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 8,
                            ),
                            child: Text(
                              cell,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                          ),
                        if (!locked)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _IconActionButton(
                                  icon: Icons.edit_outlined,
                                  tooltip: 'Edit',
                                  color: AppColors.mid,
                                  onTap: () => onEdit(i),
                                ),
                                const SizedBox(width: 2),
                                _IconActionButton(
                                  icon: Icons.delete_outline,
                                  tooltip: 'Delete',
                                  color: AppColors.bad,
                                  onTap: () => onDelete(i),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _IconActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  const _IconActionButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    );
  }
}
