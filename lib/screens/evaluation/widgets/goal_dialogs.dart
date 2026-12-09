import 'package:material_ui/material_ui.dart';

import '../../../widgets/widgets.dart';
import '../../../models/models.dart';

class GoalAchievementDialog extends StatefulWidget {
  final GoalAchievement? initial;

  const GoalAchievementDialog({super.key, this.initial});

  @override
  State<GoalAchievementDialog> createState() => _GoalAchievementDialogState();
}

class _GoalAchievementDialogState extends State<GoalAchievementDialog> {
  late final _goal = TextEditingController(text: widget.initial?.goal);
  late final _target = TextEditingController(text: widget.initial?.target);
  late final _achievement = TextEditingController(
    text: widget.initial?.achievement,
  );
  late final _remarks = TextEditingController(text: widget.initial?.remarks);
  late String _status = widget.initial?.status ?? '';

  @override
  void dispose() {
    for (final c in [_goal, _target, _achievement, _remarks]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (_goal.text.trim().isEmpty) {
      showMessage(context, 'Please enter Goal / KPI');
      return;
    }
    if (_target.text.trim().isEmpty) {
      showMessage(context, 'Please enter Target / KPI');
      return;
    }
    if (_achievement.text.trim().isEmpty) {
      showMessage(context, 'Please enter Achievement');
      return;
    }
    if (_status.isEmpty) {
      showMessage(context, 'Please select Status'); // required on the server
      return;
    }
    Navigator.pop(
      context,
      GoalAchievement(
        goal: _goal.text.trim(),
        target: _target.text.trim(),
        achievement: _achievement.text.trim(),
        status: _status,
        remarks: _remarks.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _GoalDialogFrame(
      title: '${widget.initial == null ? 'Add' : 'Edit'} Goal Achievement',
      onSave: _save,
      children: [
        _TextInput(label: 'Goal / KPI', controller: _goal, required: true),
        _TextInput(label: 'Target / KPI', controller: _target, required: true),
        _TextInput(
          label: 'Achievement',
          controller: _achievement,
          required: true,
        ),
        DropdownField(
          label: 'Status',
          required: true,
          options: goalStatusLabels.values.toList(),
          iconFor: (label) => switch (label) {
            'Achieved' => Icons.check_circle_outline_rounded,
            'Partial' => Icons.timelapse_rounded,
            _ => Icons.highlight_off_rounded,
          },
          value: goalStatusLabels[_status],
          onChanged: (label) => setState(
            () => _status = goalStatusLabels.entries.firstWhere((e) => e.value == label).key,
          ),
        ),
        TextAreaField(
          label: 'Remarks',
          controller: _remarks,
          required: false,
          hint: 'Add remarks…',
        ),
      ],
    );
  }
}

class FutureGoalDialog extends StatefulWidget {
  final FutureGoal? initial;

  const FutureGoalDialog({super.key, this.initial});

  @override
  State<FutureGoalDialog> createState() => _FutureGoalDialogState();
}

class _FutureGoalDialogState extends State<FutureGoalDialog> {
  late final _area = TextEditingController(text: widget.initial?.area);
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );
  late final _target = TextEditingController(text: widget.initial?.target);
  late final _timeline = TextEditingController(text: widget.initial?.timeline);
  late final _remarks = TextEditingController(text: widget.initial?.remarks);

  @override
  void dispose() {
    for (final c in [_area, _description, _target, _timeline, _remarks]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (_area.text.trim().isEmpty) {
      showMessage(context, 'Please enter Goal Area');
      return;
    }
    if (_description.text.trim().isEmpty) {
      showMessage(context, 'Please enter Description');
      return;
    }
    if (_target.text.trim().isEmpty) {
      showMessage(context, 'Please enter Target / KPI');
      return;
    }
    if (_timeline.text.trim().isEmpty) {
      showMessage(context, 'Please enter Timeline'); // required on the server
      return;
    }
    Navigator.pop(
      context,
      FutureGoal(
        area: _area.text.trim(),
        description: _description.text.trim(),
        target: _target.text.trim(),
        timeline: _timeline.text.trim(),
        remarks: _remarks.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _GoalDialogFrame(
      title: '${widget.initial == null ? 'Add' : 'Edit'} Future Goal',
      onSave: _save,
      children: [
        _TextInput(label: 'Goal Area', controller: _area, required: true),
        _TextInput(
          label: 'Description',
          controller: _description,
          required: true,
        ),
        _TextInput(label: 'Target / KPI', controller: _target, required: true),
        _TextInput(label: 'Timeline', controller: _timeline, required: true),
        TextAreaField(
          label: 'Remarks',
          controller: _remarks,
          required: false,
          hint: 'Add remarks…',
        ),
      ],
    );
  }
}

class _GoalDialogFrame extends StatelessWidget {
  final String title;
  final VoidCallback onSave;
  final List<Widget> children;

  const _GoalDialogFrame({
    required this.title,
    required this.onSave,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    // Full screen width; fields already space themselves (FieldLabel).
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      title: Text(title),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: onSave, child: const Text('Save')),
      ],
    );
  }
}

class _TextInput extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool required;

  const _TextInput({
    required this.label,
    required this.controller,
    this.required = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FieldLabel(
        text: label,
        required: required,
        child: TextField(
          controller: controller,
          minLines: 1,
          maxLines: 2,
          textAlignVertical: TextAlignVertical.top,
          decoration: appInputDecoration(),
        ),
      ),
    );
  }
}
