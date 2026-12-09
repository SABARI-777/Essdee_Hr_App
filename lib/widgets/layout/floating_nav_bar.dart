import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';

class FloatingNavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const FloatingNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}

/// Plain white pill floating above the bottom edge. One highlight slides
/// to the selected tab: the only animation, so it stays smooth. The page
/// must be a Scaffold with extendBody, and its lists pad by
/// MediaQuery.paddingOf(context).bottom so nothing hides behind the bar.
class FloatingNavBar extends StatelessWidget {
  final List<FloatingNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const double height = 62;
  static const _radius = BorderRadius.all(Radius.circular(31));
  static const _slide = Duration(milliseconds: 260);

  const FloatingNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  }) : assert(items.length > 0, 'FloatingNavBar needs at least one tab');

  @override
  Widget build(BuildContext context) {
    final count = items.length;
    // -1 = first tab, 1 = last tab.
    final x = count == 1 ? 0.0 : -1 + 2 * selectedIndex / (count - 1);
    // A 10 dp gap above the system navigation bar, not inside it.
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            borderRadius: _radius,
            boxShadow: [
              BoxShadow(
                color: AppColors.navShadow,
                blurRadius: 28,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Container(
            height: height,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: _radius,
              border: Border.all(color: AppColors.line),
            ),
            child: Stack(
              children: [
                AnimatedAlign(
                  duration: _slide,
                  curve: Curves.easeOutCubic,
                  alignment: Alignment(x, 0),
                  child: FractionallySizedBox(
                    widthFactor: 1 / count,
                    heightFactor: 1,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.soft,
                        borderRadius: BorderRadius.all(Radius.circular(26)),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < count; i++)
                      Expanded(
                        child: _NavItem(
                          item: items[i],
                          selected: i == selectedIndex,
                          onTap: () => onSelected(i),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final FloatingNavItem item;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.accent : AppColors.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? item.selectedIcon : item.icon,
              size: 22,
              color: color,
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10.5,
                  color: color,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
