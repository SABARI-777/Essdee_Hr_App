import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import 'form_fields.dart';

/// Dropdown with a "Select ..." hint. The options float as a card right
/// below the field, over the page; each option is a small tile with an
/// optional icon ([iconFor]) and a radio mark. Tapping outside closes it.
class DropdownField extends StatefulWidget {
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
  State<DropdownField> createState() => _DropdownFieldState();
}

class _DropdownFieldState extends State<DropdownField> {
  final _menu = OverlayPortalController();
  final _link = LayerLink();
  final _boxKey = GlobalKey();
  double _width = 0;

  String? get _selected =>
      widget.options.contains(widget.value) ? widget.value : null;

  Future<void> _toggle() async {
    if (_menu.isShowing) return _close();
    final boxContext = _boxKey.currentContext!;
    // Make room for the card under the field.
    await Scrollable.ensureVisible(
      boxContext,
      alignment: 0.15,
      duration: const Duration(milliseconds: 150),
    );
    if (!mounted || !boxContext.mounted) return;
    _width = boxContext.size!.width;
    setState(_menu.show);
  }

  void _close() => setState(_menu.hide);

  void _pick(String option) {
    _close();
    widget.onChanged?.call(option);
  }

  @override
  Widget build(BuildContext context) {
    final isOpen = _menu.isShowing;
    return FieldLabel(
      text: widget.label,
      required: widget.required,
      child: TapRegion(
        groupId: _menu,
        onTapOutside: isOpen ? (_) => _close() : null,
        child: OverlayPortal(
          controller: _menu,
          overlayChildBuilder: (context) => CompositedTransformFollower(
            link: _link,
            targetAnchor: Alignment.bottomLeft,
            offset: const Offset(0, 6),
            child: Align(
              alignment: Alignment.topLeft,
              child: TapRegion(
                groupId: _menu,
                child: SizedBox(
                  width: _width,
                  child: DropdownOptionList(
                    options: widget.options,
                    selected: _selected,
                    iconFor: widget.iconFor,
                    onPick: _pick,
                  ),
                ),
              ),
            ),
          ),
          child: CompositedTransformTarget(
            link: _link,
            child: DropdownBox(
              key: _boxKey,
              text: _selected,
              hint: 'Select ${widget.label.toLowerCase()}',
              isOpen: isOpen,
              onTap: widget.onChanged == null ? null : _toggle,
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

  const DropdownOptionList({
    super.key,
    required this.options,
    required this.selected,
    required this.iconFor,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 6,
      shadowColor: const Color(0x55330223),
      borderRadius: BorderRadius.circular(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 300),
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.all(8),
          itemCount: options.length,
          separatorBuilder: (_, _) => const SizedBox(height: 6),
          itemBuilder: (context, index) {
            final option = options[index];
            return DropdownOptionTile(
              text: option,
              icon: iconFor?.call(option),
              isSelected: option == selected,
              onTap: () => onPick(option),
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

  const DropdownOptionTile({
    super.key,
    required this.text,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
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
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.white : AppColors.field,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      icon,
                      size: 17,
                      color: isSelected ? AppColors.mid : AppColors.muted,
                    ),
                  ),
                  const SizedBox(width: 10),
                ] else
                  const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                Icon(
                  isSelected
                      ? Icons.check_circle_outline_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 18,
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
