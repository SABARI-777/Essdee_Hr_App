import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../providers/evaluation/evaluation_providers.dart';
import '../../widgets/widgets.dart';
import 'widgets/evaluation_sections.dart';
import 'widgets/goal_dialogs.dart';
import 'widgets/goal_sections.dart';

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
    // Fresh form state when the saved status changes (submit).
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
    for (var i = 0; i < widget.initial.questions.length; i++)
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

  /// The form as last loaded or saved, to tell whether anything changed.
  late String _savedSnapshot;

  @override
  void initState() {
    super.initState();
    _savedSnapshot = _snapshot();
  }

  String _snapshot() => jsonEncode(_collect(EvaluationStatus.draft).toJson());

  bool get _hasUnsavedChanges => !_locked && _snapshot() != _savedSnapshot;

  bool _isAskingToLeave = false;

  Future<void> _confirmLeave() async {
    // Not while saving, and one question at a time (Back pressed twice).
    if (_busy || _isAskingToLeave) return;
    _isAskingToLeave = true;
    try {
      if (_hasUnsavedChanges && !await confirmLeaveWithoutSaving(context)) return;
      if (mounted) Navigator.pop(context);
    } finally {
      _isAskingToLeave = false;
    }
  }

  @override
  void dispose() {
    for (final c in [..._explanations, _strengths, _improvements, _feedback]) {
      c.dispose();
    }
    super.dispose();
  }

  Evaluation _collect(EvaluationStatus status) => Evaluation(
    formId: widget.initial.formId,
    status: status,
    questions: widget.initial.questions,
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

  Future<bool> _save(EvaluationStatus status) async {
    setState(() => _busy = true);
    try {
      await EvaluationActions(ref).saveEvaluation(_collect(status));
      _savedSnapshot = _snapshot();
      return true;
    } catch (e) {
      if (mounted) {
        showMessage(
          context,
          readableError(e, "Couldn't save the evaluation. Try again."),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    final draft = _collect(EvaluationStatus.draft);
    final problem = draft.submitProblem;
    if (problem != null) {
      await showActionRequired(context, 'Complete your evaluation!', problem);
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
    return PopScope(
      // Ask before leaving with unsaved changes (back button or gesture).
      canPop: _locked,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: SubPageScaffold(
        title: 'Self Evaluation',
        bottomButtons: _locked
            ? const [EvaluationSubmittedBadge()]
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
            for (final (i, question) in widget.initial.questions.indexed)
              EvaluationTopicCard(
                number: i + 1,
                title: question.criteria,
                description: question.description,
                rating: _ratings[i],
                onRatingChanged: _locked
                    ? null
                    : (n) => setState(() => _ratings[i] = n),
                explanation: _explanations[i],
                enabled: !_locked,
              ),
            EvaluationTextCard(
              title: 'Key Strengths',
              label: 'Key Strengths',
              hint: 'Write your key strengths…',
              controller: _strengths,
              enabled: !_locked,
            ),
            EvaluationTextCard(
              title: 'Areas of Improvement',
              label: 'Areas of Improvement',
              hint: 'Write your areas of improvement…',
              controller: _improvements,
              enabled: !_locked,
            ),
            GoalAchievementsCard(
              achievements: _achievements,
              locked: _locked,
              onAdd: () => _editAchievement(),
              onEdit: _editAchievement,
              onDelete: _deleteAchievement,
            ),
            FutureGoalsCard(
              goals: _goals,
              locked: _locked,
              onAdd: () => _editGoal(),
              onEdit: _editGoal,
              onDelete: _deleteGoal,
            ),
            EvaluationTextCard(
              title: 'Feedback: Your Voice Matters',
              label: 'Feedback',
              hint: 'Feedback for your manager or organisation…',
              controller: _feedback,
              enabled: !_locked,
            ),
          ],
        ),
      ),
    );
  }
}
