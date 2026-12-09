import 'package:material_ui/material_ui.dart';

import '../../../constants/app_colors.dart';
import '../../../widgets/widgets.dart';

class ThreeColumnGoalTableCard extends StatelessWidget {
  final String title;
  final List<String> headers;
  final bool locked;
  final List<List<String>> rows;
  final String addTooltip;
  final VoidCallback onAdd;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onDelete;

  const ThreeColumnGoalTableCard({
    super.key,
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
          GoalTable(
            headers: headers,
            rows: rows,
            locked: locked,
            onEdit: onEdit,
            onDelete: onDelete,
          ),
      ],
    );
  }
}

class GoalTable extends StatelessWidget {
  final List<String> headers;
  final List<List<String>> rows;
  final bool locked;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onDelete;

  const GoalTable({
    super.key,
    required this.headers,
    required this.rows,
    required this.locked,
    required this.onEdit,
    required this.onDelete,
  });

  static const _cellPadding = EdgeInsets.symmetric(vertical: 10, horizontal: 8);

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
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
            if (!locked) 3: const FixedColumnWidth(100), // two 48 dp buttons
          },
          children: [
            headerRow,
            for (var i = 0; i < rows.length; i++) getBodyRow(i),
          ],
        ),
      ),
    );
  }

  TableRow get headerRow => TableRow(
    decoration: const BoxDecoration(color: AppColors.soft),
    children: [
      for (final header in headers)
        Padding(
          padding: _cellPadding,
          child: Text(
            header,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      if (!locked)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 10, horizontal: 4),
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
  );

  TableRow getBodyRow(int index) => TableRow(
    decoration: BoxDecoration(
      color: index.isEven ? Colors.white : AppColors.field,
    ),
    children: [
      for (final cell in rows[index])
        Padding(
          padding: _cellPadding,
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
        GoalRowActions(
          onEdit: () => onEdit(index),
          onDelete: () => onDelete(index),
        ),
    ],
  );
}

class GoalRowActions extends StatelessWidget {
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const GoalRowActions({
    super.key,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconActionButton(
            icon: Icons.edit_outlined,
            tooltip: 'Edit',
            color: AppColors.mid,
            onTap: onEdit,
          ),
          IconActionButton(
            icon: Icons.delete_outline,
            tooltip: 'Delete',
            color: AppColors.bad,
            onTap: onDelete,
          ),
        ],
      ),
    );
  }
}

class IconActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  const IconActionButton({
    super.key,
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
        // A 17 px icon in the 48 dp touch area Android asks for.
        child: SizedBox.square(
          dimension: 48,
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    );
  }
}
