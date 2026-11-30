import 'package:material_ui/material_ui.dart';

import '../../../constants/app_colors.dart';
import '../../../widgets/widgets.dart';

/// One numbered evaluation topic: description, star rating and explanation.
class EvaluationTopicCard extends StatelessWidget {
  final int number;
  final String title;
  final String description;
  final int? rating;
  final ValueChanged<int>? onRatingChanged;
  final TextEditingController explanation;
  final bool enabled;

  const EvaluationTopicCard({
    super.key,
    required this.number,
    required this.title,
    required this.description,
    required this.rating,
    required this.onRatingChanged,
    required this.explanation,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    return FormSectionCard(
      title: '$number. $title',
      children: [
        Text(
          description,
          style: const TextStyle(fontSize: 12, color: AppColors.muted),
        ),
        const SizedBox(height: 8),
        const Text(
          'Rating *',
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
        const SizedBox(height: 4),
        RatingRow(value: rating, onChanged: onRatingChanged),
        const SizedBox(height: 8),
        TextAreaField(
          label: 'Explanation',
          controller: explanation,
          enabled: enabled,
          hint: 'Write your explanation…',
        ),
      ],
    );
  }
}

/// Card holding a single optional free-text answer.
class EvaluationTextCard extends StatelessWidget {
  final String? title;
  final String label;
  final String hint;
  final TextEditingController controller;
  final bool enabled;

  const EvaluationTextCard({
    super.key,
    this.title,
    required this.label,
    required this.hint,
    required this.controller,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    return FormSectionCard(
      title: title,
      children: [
        TextAreaField(
          label: label,
          controller: controller,
          enabled: enabled,
          required: false,
          hint: hint,
        ),
      ],
    );
  }
}

/// Shown in the bottom bar once the evaluation is submitted.
class EvaluationSubmittedBadge extends StatelessWidget {
  const EvaluationSubmittedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: StatusBadge.custom(label: 'Submitted', color: AppColors.ok),
    );
  }
}

/// Star rating (1..5); filled stars get a deeper gold as the rating rises.
class RatingRow extends StatelessWidget {
  final int? value;
  final ValueChanged<int>? onChanged;

  const RatingRow({super.key, required this.value, required this.onChanged});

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
