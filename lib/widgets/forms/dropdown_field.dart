import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import 'form_fields.dart';

/// Dropdown with a "Select ..." hint. Tapping it opens the option list as a
/// popup right below the field, with everything else blurred behind it.
/// Tapping the blur closes it.
class DropdownField extends StatefulWidget {
  final String label;
  final List<String> options;
  final String? value;
  final ValueChanged<String>? onChanged;
  final bool required;

  const DropdownField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.required = true,
  });

  @override
  State<DropdownField> createState() => _DropdownFieldState();
}

class _DropdownFieldState extends State<DropdownField> {
  final _boxKey = GlobalKey();
  bool _isOpen = false;

  String? get _selected =>
      widget.options.contains(widget.value) ? widget.value : null;
  String get _hint => 'Select ${widget.label.toLowerCase()}';

  Future<void> _open() async {
    final boxContext = _boxKey.currentContext!;
    // Scroll the field up first so the list has room below it.
    await Scrollable.ensureVisible(
      boxContext,
      alignment: 0.2,
      duration: const Duration(milliseconds: 200),
    );
    if (!mounted || !boxContext.mounted) return;
    final box = boxContext.findRenderObject()! as RenderBox;
    setState(() => _isOpen = true);
    final picked = await Navigator.of(context, rootNavigator: true).push(
      DropdownPopupRoute(
        fieldRect: box.localToGlobal(Offset.zero) & box.size,
        options: widget.options,
        selected: _selected,
        hint: _hint,
      ),
    );
    if (!mounted) return;
    setState(() => _isOpen = false);
    if (picked != null) widget.onChanged?.call(picked);
  }

  @override
  Widget build(BuildContext context) {
    return FieldLabel(
      text: widget.label,
      required: widget.required,
      child: DropdownBox(
        key: _boxKey,
        text: _selected,
        hint: _hint,
        isOpen: _isOpen,
        onTap: widget.onChanged == null ? null : _open,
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

/// Full-screen popup: blurred page, a sharp copy of the field at its place,
/// and the option list right below it. Pops with the picked option.
class DropdownPopupRoute extends PopupRoute<String> {
  final Rect fieldRect;
  final List<String> options;
  final String? selected;
  final String hint;

  DropdownPopupRoute({
    required this.fieldRect,
    required this.options,
    required this.selected,
    required this.hint,
  });

  @override
  Color? get barrierColor => null; // the page draws its own blur

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Close';

  @override
  Duration get transitionDuration => const Duration(milliseconds: 150);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final screen = MediaQuery.of(context);
    final maxListHeight =
        screen.size.height - fieldRect.bottom - screen.viewPadding.bottom - 16;
    return FadeTransition(
      opacity: animation,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                  child: const ColoredBox(color: Color(0x33000000)),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: fieldRect,
              child: DropdownBox(
                text: selected,
                hint: hint,
                isOpen: true,
                onTap: () => Navigator.pop(context),
              ),
            ),
            Positioned(
              left: fieldRect.left,
              top: fieldRect.bottom + 4,
              width: fieldRect.width,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: maxListHeight.clamp(120, double.infinity),
                ),
                child: DropdownOptionList(
                  options: options,
                  selected: selected,
                  onPick: (option) => Navigator.pop(context, option),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The open list: white box, one row per option, a line between rows.
class DropdownOptionList extends StatelessWidget {
  final List<String> options;
  final String? selected;
  final ValueChanged<String> onPick;

  const DropdownOptionList({
    super.key,
    required this.options,
    required this.selected,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.midLine),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, option) in options.indexed)
              DropdownOptionRow(
                text: option,
                isSelected: option == selected,
                hasDivider: index < options.length - 1,
                onPressed: () => onPick(option),
              ),
          ],
        ),
      ),
    );
  }
}

/// One option in the open dropdown list.
class DropdownOptionRow extends StatelessWidget {
  final String text;
  final bool isSelected;
  final bool hasDivider;
  final VoidCallback onPressed;

  const DropdownOptionRow({
    super.key,
    required this.text,
    required this.isSelected,
    required this.hasDivider,
    required this.onPressed,
  });

  static const _highlight = Color(0xFFE2DCDC);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? _highlight : Colors.white,
      child: InkWell(
        onTap: onPressed,
        hoverColor: _highlight,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            border: hasDivider
                ? const Border(bottom: BorderSide(color: AppColors.line))
                : null,
          ),
          child: Text(
            text,
            style: const TextStyle(fontSize: 14, color: AppColors.ink),
          ),
        ),
      ),
    );
  }
}
