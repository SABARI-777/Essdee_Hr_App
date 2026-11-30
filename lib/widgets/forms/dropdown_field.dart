import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import 'form_fields.dart';

/// Dropdown with a "Select ..." hint. Tapping it opens a DirectSelect-style
/// picker ([DropdownPopupRoute]) centred on the field.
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
    // Bring the field near the middle so the wheel has room above and below.
    await Scrollable.ensureVisible(
      boxContext,
      alignment: 0.4,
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

/// DirectSelect-style picker: the page is blurred, the options form a
/// full-height scroll wheel whose highlighted band sits exactly on the field,
/// and rows shrink and fade away from the band. Tapping a row picks it;
/// tapping outside the wheel closes without a change.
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
  Duration get transitionDuration => const Duration(milliseconds: 180);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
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
                  filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: const ColoredBox(color: Color(0xCCFFFFFF)),
                ),
              ),
            ),
            DirectSelectWheel(
              fieldRect: fieldRect,
              options: options,
              selected: selected,
              onPick: (option) => Navigator.pop(context, option),
            ),
          ],
        ),
      ),
    );
  }
}

/// The scroll wheel of a [DropdownPopupRoute], centred on the field.
class DirectSelectWheel extends StatefulWidget {
  final Rect fieldRect;
  final List<String> options;
  final String? selected;
  final ValueChanged<String> onPick;

  const DirectSelectWheel({
    super.key,
    required this.fieldRect,
    required this.options,
    required this.selected,
    required this.onPick,
  });

  @override
  State<DirectSelectWheel> createState() => _DirectSelectWheelState();
}

class _DirectSelectWheelState extends State<DirectSelectWheel> {
  late final FixedExtentScrollController _controller =
      FixedExtentScrollController(initialItem: _current);
  late int _current = widget.selected == null
      ? 0
      : widget.options.indexOf(widget.selected!);

  double get _itemExtent =>
      widget.fieldRect.height < 48 ? 48 : widget.fieldRect.height;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Tapped row, counted from the band: rows above are negative.
  void _onTapUp(TapUpDetails details, double bandCenter) {
    final offset = ((details.localPosition.dy - bandCenter) / _itemExtent)
        .round();
    final index = _current + offset;
    if (index >= 0 && index < widget.options.length) {
      widget.onPick(widget.options[index]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context);
    final center = widget.fieldRect.center.dy;
    final room = [
      center - screen.viewPadding.top - 8,
      screen.size.height - screen.viewPadding.bottom - 8 - center,
    ].reduce((a, b) => a < b ? a : b);
    final half = room < _itemExtent ? _itemExtent : room;
    return Stack(
      children: [
        Positioned(
          left: widget.fieldRect.left,
          width: widget.fieldRect.width,
          top: center - _itemExtent / 2,
          height: _itemExtent,
          child: const DirectSelectBand(),
        ),
        Positioned(
          left: widget.fieldRect.left,
          width: widget.fieldRect.width,
          top: center - half,
          height: half * 2,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) => _onTapUp(details, half),
            child: ListWheelScrollView.useDelegate(
              controller: _controller,
              itemExtent: _itemExtent,
              diameterRatio: 3,
              perspective: 0.002,
              overAndUnderCenterOpacity: 0.45,
              physics: const FixedExtentScrollPhysics(),
              onSelectedItemChanged: (index) =>
                  setState(() => _current = index),
              childDelegate: ListWheelChildListDelegate(
                children: [
                  for (final (index, option) in widget.options.indexed)
                    DropdownOptionRow(
                      text: option,
                      isSelected: index == _current,
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Highlighted band behind the wheel row that lines up with the field.
class DirectSelectBand extends StatelessWidget {
  const DirectSelectBand({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.accent),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33330223),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
    );
  }
}

/// One option in the wheel; the one in the band is bold and in brand colour.
class DropdownOptionRow extends StatelessWidget {
  final String text;
  final bool isSelected;

  const DropdownOptionRow({
    super.key,
    required this.text,
    required this.isSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: isSelected ? 16 : 15,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          color: isSelected ? AppColors.accent : AppColors.ink,
        ),
      ),
    );
  }
}
