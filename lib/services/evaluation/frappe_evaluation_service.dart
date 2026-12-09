import '../../models/evaluation.dart';
import '../core/api_client.dart';
import '../core/frappe_session.dart';
import 'evaluation_service.dart';

class FrappeEvaluationService implements EvaluationService {
  final FrappeSession session;

  FrappeEvaluationService(this.session);

  @override
  void clearSession() => session.clear();

  @override
  Future<Evaluation> fetchEvaluation() async {
    final me = await session.me();
    final forms = await session.api.get('essdee_attendance.api.get_evaluation_forms',
        {'employee': me.employeeId}) as List;
    if (forms.isEmpty) return const Evaluation(formId: '');
    final form = forms.last as Map<String, dynamic>;
    final rows = (form['questions'] as List? ?? const []).cast<Map<String, dynamic>>();
    return Evaluation(
      formId: form['name'] as String? ?? '',
      modifiedAt: DateTime.tryParse(form['modified'] as String? ?? ''),
      status: form['status'] == 'Submitted' ? EvaluationStatus.submitted : EvaluationStatus.draft,
      questions: rows.isEmpty ? defaultEvaluationQuestions : [for (final q in rows) EvaluationQuestion.fromJson(q)],
      ratings: {
        for (final (i, q) in rows.indexed)
          // Frappe may send 4 or 4.0.
          if (q['rating'] case final num rating when rating > 0) i: rating.round(),
      },
      explanations: {
        for (final (i, q) in rows.indexed)
          if (q['explanation'] case final String text when text.isNotEmpty) i: text,
      },
      keyStrengths: form['key_strengths'] as String? ?? '',
      areasOfImprovement: form['areas_of_improvement'] as String? ?? '',
      feedback: form['feedback'] as String? ?? '',
      achievements: [
        for (final g in (form['goal_acheivements'] as List? ?? const []).cast<Map<String, dynamic>>())
          GoalAchievement(
            goal: g['goalkpi'] as String? ?? '',
            target: g['target'] as String? ?? '',
            achievement: g['acheivement'] as String? ?? '',
            status: g['statusapn'] as String? ?? '',
            remarks: g['remarks'] as String? ?? '',
          ),
      ],
      goals: [
        for (final g in (form['future_goals'] as List? ?? const []).cast<Map<String, dynamic>>())
          FutureGoal(
            area: g['goal_area'] as String? ?? '',
            description: g['description'] as String? ?? '',
            target: g['targetkpi'] as String? ?? '',
            timeline: g['timeline'] as String? ?? '',
            remarks: g['remarks'] as String? ?? '',
          ),
      ],
    );
  }

  @override
  Future<void> saveEvaluation(Evaluation evaluation) async {
    if (evaluation.formId.isEmpty) throw const ApiException('No evaluation form is assigned to you');
    final questions = evaluation.questions;
    await session.api.post('essdee_attendance.api.update_evaluation_form', {
      'doc_name': evaluation.formId,
      'answers': [
        for (final (i, question) in questions.indexed)
          {
            ...question.toJson(),
            'rating': evaluation.ratings[i] ?? 0,
            'explanation': evaluation.explanations[i] ?? '',
          },
      ],
      'key_strengths': evaluation.keyStrengths,
      'area_of_improvement': evaluation.areasOfImprovement,
      'feedback': evaluation.feedback,
      'goals': [
        for (final a in evaluation.achievements)
          {'goalkpi': a.goal, 'target': a.target, 'acheivement': a.achievement,
            'statusapn': a.status, 'remarks': a.remarks},
      ],
      'future_goals': [
        for (final g in evaluation.goals)
          {'goal_area': g.area, 'description': g.description, 'targetkpi': g.target,
            'timeline': g.timeline, 'remarks': g.remarks},
      ],
      'submit': evaluation.isSubmitted ? 1 : 0,
    });
  }
}
