import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';

/// Section title (16px, semibold) used inside cards and lists.
class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.accent,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Label on the left, value on the right, line under it (.kv in the HTML).
class KeyValueRow extends StatelessWidget {
  final String label;
  final Widget value;
  final bool showDivider;

  KeyValueRow({super.key, required this.label, required String text, this.showDivider = true})
      : value = Text(text, style: const TextStyle(fontSize: 14, color: AppColors.ink));

  const KeyValueRow.widget({
    super.key,
    required this.label,
    required this.value,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(bottom: BorderSide(color: AppColors.line))
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Align(alignment: Alignment.centerLeft, child: value)),
        ],
      ),
    );
  }
}
