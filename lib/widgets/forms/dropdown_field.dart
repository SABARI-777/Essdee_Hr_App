import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import 'form_fields.dart';

/// Dropdown with a "Select ..." hint. The options float as a card right
/// below the field, over the page; each option is a small tile with an
/// optional icon ([iconFor]) and a radio mark. Tapping outside closes it.
class DropdownField extends StatelessWidget {
  final String label;
  final List<String> options;
  final String? value;
  final ValueChanged<String>? onChanged;
  final bool required;
  final IconData Function(String option)? iconFor;

  const DropdownField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.required = true,
    this.iconFor,
  });

  @override
  Widget build(BuildContext context) {
    final selected = options.contains(value) ? value : null;
    return FieldLabel(
      text: label,
      required: required,
      child: DropdownAnchor(
        options: options,
        selected: selected,
        iconFor: iconFor,
        onPick: onChanged,
        scrollIntoView: true,
        builder: (context, isOpen, toggle) => DropdownBox(
          text: selected,
          hint: 'Select ${label.toLowerCase()}',
          isOpen: isOpen,
          onTap: toggle,
        ),
      ),
    );
  }
}

/// Opens a [DropdownOptionList] under the widget [builder] makes, as wide as
/// it ([menuWidth] null) or [menuWidth] wide and right aligned. Picking an
/// option or tapping outside closes it. [onPick] null -> it never opens.
class DropdownAnchor extends StatefulWidget {
  final List<String> options;
  final String? selected;
  final IconData Function(String option)? iconFor;
  final ValueChanged<String>? onPick;
  final double? menuWidth;
  final bool scrollIntoView;
  final bool dense;
  final Widget Function(BuildContext context, bool isOpen, VoidCallback? toggle)
  builder;

  const DropdownAnchor({
    super.key,
    required this.options,
    required this.selected,
    required this.onPick,
    required this.builder,
    this.iconFor,
    this.menuWidth,
    this.scrollIntoView = false,
    this.dense = false,
  });

  @override
  State<DropdownAnchor> createState() => _DropdownAnchorState();
}

class _DropdownAnchorState extends State<DropdownAnchor> {
  final _menu = OverlayPortalController();
  final _link = LayerLink();
  final _fieldKey = GlobalKey();
  double _width = 0;
  bool _opensAbove = false;
  double _maxHeight = DropdownOptionList.defaultMaxHeight;

  bool get _alignRight => widget.menuWidth != null;

  Future<void> _toggle() async {
    if (_menu.isShowing) return _close();
    final fieldContext = _fieldKey.currentContext;
    if (fieldContext == null) return;
    if (widget.scrollIntoView) {
      // Make room for the card under the field.
      await Scrollable.ensureVisible(
        fieldContext,
        alignment: 0.15,
        duration: const Duration(milliseconds: 150),
      );
      if (!mounted || !fieldContext.mounted) return;
    }
    final field = fieldContext.findRenderObject() as RenderBox?;
    if (field == null || !field.hasSize) return;
    _width = widget.menuWidth ?? field.size.width;
    _placeMenu(fieldContext, field);
    setState(_menu.show);
  }

  /// Below the field like every dropdown, unless its options don't fit there
  /// (keyboard or screen edge) and there is more room above; never taller
  /// than the room it has.
  void _placeMenu(BuildContext fieldContext, RenderBox field) {
    final media = MediaQuery.of(fieldContext);
    final top = field.localToGlobal(Offset.zero).dy;
    final below = media.size.height - media.viewInsets.bottom - media.padding.bottom - top - field.size.height;
    final above = top - media.padding.top;
    const gap = 6 + 8.0;
    final needed = DropdownOptionList.heightFor(widget.options.length, dense: widget.dense) + gap;
    _opensAbove = below < needed && above > below;
    _maxHeight = ((_opensAbove ? above : below) - gap).clamp(120.0, DropdownOptionList.defaultMaxHeight);
  }

  void _close() => setState(_menu.hide);

  void _pick(String option) {
    _close();
    widget.onPick?.call(option);
  }

  /// The list floats in the navigator's overlay, above every page, so close
  /// it once its page is no longer on top: popped (system back), covered by a
  /// new page, or its tab switched away (TickerMode off).
  bool _onTop = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _onTop =
        (ModalRoute.of(context)?.isCurrent ?? true) &&
        TickerMode.valuesOf(context).enabled;
    if (!_onTop && _menu.isShowing) {
      // Hidden in this very frame (the overlay builder checks _onTop); the
      // controller itself closes after it, as it can't change mid-build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _menu.isShowing) _close();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOpen = _menu.isShowing;
    return TapRegion(
      groupId: _menu,
      onTapOutside: isOpen ? (_) => _close() : null,
      child: OverlayPortal(
        controller: _menu,
        overlayChildBuilder: (context) => !_onTop
            ? const SizedBox.shrink()
            : CompositedTransformFollower(
                link: _link,
                // Hidden, not drawn at the screen's corner, while the field is off screen.
                showWhenUnlinked: false,
                // The Align below fills the overlay, so anchor its top-left corner (bottom-left
                // when above) and shift a right-aligned menu left by its own width.
                targetAnchor: switch ((_opensAbove, _alignRight)) {
                  (false, false) => Alignment.bottomLeft,
                  (false, true) => Alignment.bottomRight,
                  (true, false) => Alignment.topLeft,
                  (true, true) => Alignment.topRight,
                },
                followerAnchor: _opensAbove ? Alignment.bottomLeft : Alignment.topLeft,
                offset: Offset(_alignRight ? -_width : 0, _opensAbove ? -6 : 6),
                child: Align(
                  alignment: _opensAbove ? Alignment.bottomLeft : Alignment.topLeft,
                  child: TapRegion(
                    groupId: _menu,
                    child: SizedBox(
                      width: _width,
                      child: DropdownOptionList(
                        options: widget.options,
                        selected: widget.selected,
                        iconFor: widget.iconFor,
                        onPick: _pick,
                        dense: widget.dense,
                        maxHeight: _maxHeight,
                      ),
                    ),
                  ),
                ),
              ),
        child: CompositedTransformTarget(
          link: _link,
          child: KeyedSubtree(
            key: _fieldKey,
            child: widget.builder(
              context,
              isOpen,
              widget.onPick == null ? null : _toggle,
            ),
          ),
        ),
      ),
    );
  }
}

/// The closed field: value (or grey hint) and a down arrow.
class DropdownBox extends StatelessWidget {
  final String? text;
  final String hint;
  final bool isOpen;
  final VoidCallback? onTap;

  const DropdownBox({
    super.key,
    required this.text,
    required this.hint,
    required this.isOpen,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        isFocused: isOpen,
        isEmpty: text == null,
        decoration: appInputDecoration(
          hint: hint,
          suffixIcon: Icon(
            isOpen
                ? Icons.keyboard_arrow_up_rounded
                : Icons.keyboard_arrow_down_rounded,
            color: AppColors.muted,
          ),
        ).copyWith(enabled: enabled),
        child: text == null
            ? null
            : Text(
                text!,
                style: TextStyle(
                  fontSize: 14,
                  color: enabled ? AppColors.ink : AppColors.muted,
                ),
              ),
      ),
    );
  }
}

/// The floating card of option tiles.
class DropdownOptionList extends StatelessWidget {
  final List<String> options;
  final String? selected;
  final IconData Function(String option)? iconFor;
  final ValueChanged<String> onPick;
  final bool dense; // small tiles, for a filter menu
  final double maxHeight;

  static const double defaultMaxHeight = 300;

  /// The list's height for [count] one-line options, capped at [defaultMaxHeight].
  static double heightFor(int count, {bool dense = false}) {
    final (tile, spacing, padding) = dense ? (30.0, 4.0, 4.0) : (44.0, 6.0, 8.0);
    final height = count * tile + (count - 1).clamp(0, count) * spacing + 2 * padding;
    return height.clamp(0.0, defaultMaxHeight);
  }

  const DropdownOptionList({
    super.key,
    required this.options,
    required this.selected,
    required this.iconFor,
    required this.onPick,
    this.dense = false,
    this.maxHeight = DropdownOptionList.defaultMaxHeight,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 6,
      shadowColor: AppColors.menuShadow,
      borderRadius: BorderRadius.circular(dense ? 10 : 14),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: ListView.separated(
          shrinkWrap: true,
          padding: EdgeInsets.all(dense ? 4 : 8),
          itemCount: options.length,
          separatorBuilder: (_, _) => SizedBox(height: dense ? 4 : 6),
          itemBuilder: (context, index) {
            final option = options[index];
            return DropdownOptionTile(
              text: option,
              icon: iconFor?.call(option),
              isSelected: option == selected,
              onTap: () => onPick(option),
              dense: dense,
            );
          },
        ),
      ),
    );
  }
}

/// One option: icon box, bold name, radio mark. The selected one is filled
/// pink with a brand border and a check.
class DropdownOptionTile extends StatelessWidget {
  final String text;
  final IconData? icon;
  final bool isSelected;
  final VoidCallback onTap;
  final bool dense;

  const DropdownOptionTile({
    super.key,
    required this.text,
    required this.icon,
    required this.isSelected,
    required this.onTap,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(dense ? 8 : 10),
      side: BorderSide(
        color: isSelected ? AppColors.mid : AppColors.line,
        width: isSelected ? 1.2 : 1,
      ),
    );
    return Material(
      color: isSelected ? AppColors.soft : Colors.white,
      shape: shape,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: dense ? 30 : 44),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: dense ? 6 : 8,
              vertical: dense ? 3 : 6,
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: dense ? 20 : 30,
                    height: dense ? 20 : 30,
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.white : AppColors.field,
                      borderRadius: BorderRadius.circular(dense ? 5 : 8),
                    ),
                    child: Icon(
                      icon,
                      size: dense ? 13 : 17,
                      color: isSelected ? AppColors.mid : AppColors.muted,
                    ),
                  ),
                  SizedBox(width: dense ? 6 : 10),
                ] else
                  const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    text,
                    maxLines: dense ? 1 : null,
                    overflow: dense ? TextOverflow.ellipsis : null,
                    style: TextStyle(
                      fontSize: dense ? 12 : 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                Icon(
                  isSelected
                      ? Icons.check_circle_outline_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: dense ? 14 : 18,
                  color: isSelected ? AppColors.mid : AppColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
