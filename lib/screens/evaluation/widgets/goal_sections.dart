import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import 'goal_table_card.dart';

/// "Goal Achievements" table section.
class GoalAchievementsCard extends StatelessWidget {
  final List<GoalAchievement> achievements;
  final bool locked;
  final VoidCallback onAdd;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onDelete;

  const GoalAchievementsCard({
    super.key,
    required this.achievements,
    required this.locked,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return ThreeColumnGoalTableCard(
      title: 'Goal Achievements',
      headers: const ['Goal', 'Target', 'Achievement'],
      locked: locked,
      rows: [
        for (final item in achievements)
          [item.goal, item.target, item.achievement],
      ],
      addTooltip: 'Add goal achievement',
      onAdd: onAdd,
      onEdit: onEdit,
      onDelete: onDelete,
    );
  }
}

/// "Future Goals & Plans" table section.
class FutureGoalsCard extends StatelessWidget {
  final List<FutureGoal> goals;
  final bool locked;
  final VoidCallback onAdd;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onDelete;

  const FutureGoalsCard({
    super.key,
    required this.goals,
    required this.locked,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return ThreeColumnGoalTableCard(
      title: 'Future Goals & Plans',
      headers: const ['Goal Area', 'Description', 'Target'],
      locked: locked,
      rows: [
        for (final goal in goals) [goal.area, goal.description, goal.target],
      ],
      addTooltip: 'Add future goal',
      onAdd: onAdd,
      onEdit: onEdit,
      onDelete: onDelete,
    );
  }
}
