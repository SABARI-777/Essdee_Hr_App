/// The 9 rated sections of the self evaluation: (title, description).
const evaluationTopics = [
  ('Result Ownership', 'Achieves set goals and takes accountability for results.'),
  ('People Management & Coaching',
      'Develops team members, gives feedback, and encourages growth.'),
  ('Decision Making & Problem Solving',
      'Uses data and sound judgment to resolve challenges.'),
  ('Innovation & Improvement', 'Suggests new ideas and implements better methods.'),
  ('Communication & Collaboration', 'Shares clear updates and coordinates across teams.'),
  ('Attendance & Reliability', 'Maintains punctuality and dependability.'),
  ('Discipline & Behaviour', 'Follows policies and maintains professional conduct.'),
  ('Integrity', 'Demonstrates honesty, transparency, and ethical responsibility.'),
  ('Work Quality', 'Produces accurate, reliable work that meets expected standards.'),
];

enum EvaluationStatus {
  draft('Draft'),
  submitted('Submitted');

  const EvaluationStatus(this.label);
  final String label;
}

/// "Goal Achievements" entry (looking back).
class GoalAchievement {
  final String goal; // Goal / KPI (required)
  final String target;
  final String achievement;
  final String status; // A = achieved, P = partly, N = not achieved, '' = not set
  final String remarks;

  const GoalAchievement({
    required this.goal,
    this.target = '',
    this.achievement = '',
    this.status = '',
    this.remarks = '',
  });

  /// "Achievement · A" (second line in the list)
  String get summary => [achievement, status].where((s) => s.isNotEmpty).join(' · ');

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

/// "Future Goals & Plans" entry (looking forward).
class FutureGoal {
  final String area; // Goal Area (required)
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
  final String formId; // e.g. EE-00237
  final EvaluationStatus status;
  final Map<int, int> ratings; // topic index -> 1..5
  final Map<int, String> explanations; // topic index -> text
  final String keyStrengths;
  final String areasOfImprovement;
  final String feedback;
  final List<GoalAchievement> achievements;
  final List<FutureGoal> goals;

  const Evaluation({
    required this.formId,
    this.status = EvaluationStatus.draft,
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

  /// Index of the first topic missing a rating or explanation, or null.
  int? get firstIncompleteTopic {
    for (var i = 0; i < evaluationTopics.length; i++) {
      final rated = (ratings[i] ?? 0) >= 1;
      final explained = (explanations[i] ?? '').trim().isNotEmpty;
      if (!rated || !explained) return i;
    }
    return null;
  }
}
