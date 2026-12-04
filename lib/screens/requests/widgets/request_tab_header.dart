import 'package:material_ui/material_ui.dart';

import '../../../widgets/widgets.dart';
import '../../../models/models.dart';
import 'category_selector.dart';

/// Top of the My Requests and Team Requests tabs: the four category buttons,
/// then a section title with an optional [trailing] (a filter).
class RequestTabHeader extends StatelessWidget {
  final RequestCategory category;
  final ValueChanged<RequestCategory> onCategory;
  final String title;
  final Widget? trailing;

  const RequestTabHeader({
    super.key,
    required this.category,
    required this.onCategory,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      child: Column(
        children: [
          CategorySelector(selected: category, onSelected: onCategory),
          const SizedBox(height: 10),
          SectionTitle(title, trailing: trailing),
        ],
      ),
    );
  }
}
