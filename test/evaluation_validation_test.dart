import 'package:essdee_hr/models/evaluation.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

Evaluation _complete() => Evaluation(
      formId: 'EE-1',
      ratings: {for (var i = 0; i < evaluationTopics.length; i++) i: 4},
      explanations: {for (var i = 0; i < evaluationTopics.length; i++) i: 'Because $i'},
      keyStrengths: 'Ownership',
      areasOfImprovement: 'Delegation',
      feedback: 'Thanks',
      achievements: const [GoalAchievement(goal: 'Ship', target: 'v1', achievement: 'Done')],
      goals: const [FutureGoal(area: 'Flutter', description: 'Learn', target: 'App')],
    );

Evaluation _without(String field) {
  final e = _complete();
  return Evaluation(
    formId: e.formId,
    ratings: field == 'rating' ? ({...e.ratings}..remove(3)) : e.ratings,
    explanations: field == 'explanation' ? {...e.explanations, 5: '  '} : e.explanations,
    keyStrengths: field == 'strengths' ? ' ' : e.keyStrengths,
    areasOfImprovement: field == 'improvement' ? '' : e.areasOfImprovement,
    feedback: field == 'feedback' ? '' : e.feedback,
    achievements: field == 'achievements' ? const [] : e.achievements,
    goals: field == 'goals' ? const [] : e.goals,
  );
}

void main() {
  final all = 'Please give a rating and explanation for all ${evaluationTopics.length} sections.';

  test('a complete evaluation can be submitted', () {
    expect(_complete().submitProblem, isNull);
  });

  test('any missing rating or explanation gives one message for all topics', () {
    expect(const Evaluation(formId: 'EE-1').submitProblem, all);
    expect(_without('rating').submitProblem, all);
    expect(_without('explanation').submitProblem, all);
  });

  test('each other section has its own message', () {
    expect(_without('strengths').submitProblem, 'Please write your Key Strengths.');
    expect(_without('improvement').submitProblem, 'Please write your Areas of Improvement.');
    expect(_without('achievements').submitProblem, 'Please add at least one Goal Achievement.');
    expect(_without('goals').submitProblem, 'Please add at least one Future Goal.');
    expect(_without('feedback').submitProblem, 'Please write your Feedback.');
  });
}
