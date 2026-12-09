/// One rated section of the self evaluation, as HR set it up on the server.
class EvaluationQuestion {
  final String criteria;
  final String description;

  const EvaluationQuestion(this.criteria, this.description);

  Map<String, dynamic> toJson() => {'criteria': criteria, 'description': description};

  factory EvaluationQuestion.fromJson(Map<String, dynamic> j) =>
      EvaluationQuestion(j['criteria'] as String? ?? '', j['description'] as String? ?? '');
}

/// The usual 9 sections: sample data, and a form that came without questions.
const defaultEvaluationQuestions = [
  EvaluationQuestion('Result Ownership', 'Achieves set goals and takes accountability for results.'),
  EvaluationQuestion('People Management & Coaching', 'Develops team members, gives feedback, and encourages growth.'),
  EvaluationQuestion('Decision Making & Problem Solving', 'Uses data and sound judgment to resolve challenges.'),
  EvaluationQuestion('Innovation & Improvement', 'Suggests new ideas and implements better methods.'),
  EvaluationQuestion('Communication & Collaboration', 'Shares clear updates and coordinates across teams.'),
  EvaluationQuestion('Attendance & Reliability', 'Maintains punctuality and dependability.'),
  EvaluationQuestion('Discipline & Behaviour', 'Follows policies and maintains professional conduct.'),
  EvaluationQuestion('Integrity', 'Demonstrates honesty, transparency, and ethical responsibility.'),
  EvaluationQuestion('Work Quality', 'Produces accurate, reliable work that meets expected standards.'),
];

enum EvaluationStatus {
  draft('Draft'),
  submitted('Submitted');

  const EvaluationStatus(this.label);
  final String label;
}

/// Goal achievement status: server code (statusapn) -> label.
const goalStatusLabels = {'A': 'Achieved', 'P': 'Partial', 'N': 'Not Achieved'};

class GoalAchievement {
  final String goal;
  final String target;
  final String achievement;
  final String status; // server code: A, P, N, or '' when not set
  final String remarks;

  const GoalAchievement({
    required this.goal,
    this.target = '',
    this.achievement = '',
    this.status = '',
    this.remarks = '',
  });

  /// Status as shown to people, e.g. "Achieved" for A.
  String get statusLabel => goalStatusLabels[status] ?? status;

  String get summary => [achievement, statusLabel].where((s) => s.isNotEmpty).join(' · ');

  Map<String, dynamic> toJson() => {
        'goal': goal,
        'target': target,
        'achievement': achievement,
        'status': status,
        'remarks': remarks,
      };

  factory GoalAchievement.fromJson(Map<String, dynamic> j) => GoalAchievement(
        goal: j['goal'] as String,
        target: j['target'] as String? ?? '',
        achievement: j['achievement'] as String? ?? '',
        status: j['status'] as String? ?? '',
        remarks: j['remarks'] as String? ?? '',
      );
}

class FutureGoal {
  final String area;
  final String description;
  final String target;
  final String timeline;
  final String remarks;

  const FutureGoal({
    required this.area,
    this.description = '',
    this.target = '',
    this.timeline = '',
    this.remarks = '',
  });

  String get summary => [target, timeline].where((s) => s.isNotEmpty).join(' · ');

  Map<String, dynamic> toJson() => {
        'area': area,
        'description': description,
        'target': target,
        'timeline': timeline,
        'remarks': remarks,
      };

  factory FutureGoal.fromJson(Map<String, dynamic> j) => FutureGoal(
        area: j['area'] as String,
        description: j['description'] as String? ?? '',
        target: j['target'] as String? ?? '',
        timeline: j['timeline'] as String? ?? '',
        remarks: j['remarks'] as String? ?? '',
      );
}

/// The employee's self evaluation (Frappe: "Appraisal" / custom DocType).
class Evaluation {
  final String formId;
  final EvaluationStatus status;
  final List<EvaluationQuestion> questions;
  final Map<int, int> ratings; // question index -> 1..5
  final Map<int, String> explanations;
  final String keyStrengths;
  final String areasOfImprovement;
  final String feedback;
  final List<GoalAchievement> achievements;
  final List<FutureGoal> goals;

  const Evaluation({
    required this.formId,
    this.status = EvaluationStatus.draft,
    this.questions = defaultEvaluationQuestions,
    this.ratings = const {},
    this.explanations = const {},
    this.keyStrengths = '',
    this.areasOfImprovement = '',
    this.feedback = '',
    this.achievements = const [],
    this.goals = const [],
  });

  bool get isSubmitted => status == EvaluationStatus.submitted;

  // JSON map keys must be strings, so topic index 0 is saved as "0".
  Map<String, dynamic> toJson() => {
        'form_id': formId,
        'status': status.name,
        'questions': [for (final q in questions) q.toJson()],
        'ratings': {for (final e in ratings.entries) '${e.key}': e.value},
        'explanations': {for (final e in explanations.entries) '${e.key}': e.value},
        'key_strengths': keyStrengths,
        'areas_of_improvement': areasOfImprovement,
        'feedback': feedback,
        'achievements': [for (final a in achievements) a.toJson()],
        'goals': [for (final g in goals) g.toJson()],
      };

  factory Evaluation.fromJson(Map<String, dynamic> j) => Evaluation(
        formId: j['form_id'] as String,
        status: EvaluationStatus.values.byName(j['status'] as String),
        questions: j['questions'] == null // saved before questions were stored
            ? defaultEvaluationQuestions
            : [for (final q in j['questions'] as List) EvaluationQuestion.fromJson(q as Map<String, dynamic>)],
        ratings: {
          for (final e in (j['ratings'] as Map<String, dynamic>).entries)
            int.parse(e.key): e.value as int,
        },
        explanations: {
          for (final e in (j['explanations'] as Map<String, dynamic>).entries)
            int.parse(e.key): e.value as String,
        },
        keyStrengths: j['key_strengths'] as String? ?? '',
        areasOfImprovement: j['areas_of_improvement'] as String? ?? '',
        feedback: j['feedback'] as String? ?? '',
        achievements: [
          for (final a in j['achievements'] as List)
            GoalAchievement.fromJson(a as Map<String, dynamic>),
        ],
        goals: [
          for (final g in j['goals'] as List) FutureGoal.fromJson(g as Map<String, dynamic>),
        ],
      );

  bool get allTopicsComplete => [
        for (var i = 0; i < questions.length; i++)
          (ratings[i] ?? 0) >= 1 && (explanations[i] ?? '').trim().isNotEmpty,
      ].every((done) => done);

  /// What Submit still needs, in page order: one message for all the topic
  /// ratings and explanations, then one per goal section. Key Strengths, Areas
  /// of Improvement and Feedback are optional. Null when complete.
  String? get submitProblem {
    if (!allTopicsComplete) {
      return 'Please give a rating and explanation for all ${questions.length} sections.';
    }
    if (achievements.isEmpty) return 'Please add at least one Goal Achievement.';
    if (goals.isEmpty) return 'Please add at least one Future Goal.';
    return null;
  }
}
