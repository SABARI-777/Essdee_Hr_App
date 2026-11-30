import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import 'form_fields.dart';

/// Dropdown with a "Select ..." hint, picked DirectSelect-style: press and
/// hold the field to open the options around it, slide up or down to move
/// an option into the band, and lift the finger to pick it. A plain tap
/// only explains this.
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
  // An overlay, not a route: pushing a route cancels the finger that is
  // still holding the field.
  final _picker = OverlayPortalController();
  FixedExtentScrollController? _wheel; // set while the picker is open
  Rect _fieldRect = Rect.zero;
  double _startOffset = 0;

  String? get _selected =>
      widget.options.contains(widget.value) ? widget.value : null;
  String get _hint => 'Select ${widget.label.toLowerCase()}';
  int get _selectedIndex =>
      _selected == null ? 0 : widget.options.indexOf(_selected!);

  Future<void> _open() async {
    final boxContext = _boxKey.currentContext!;
    // Bring the field near the middle so the wheel has room above and below.
    await Scrollable.ensureVisible(boxContext, alignment: 0.4);
    if (!mounted || !boxContext.mounted) return;
    final box = boxContext.findRenderObject()! as RenderBox;
    _fieldRect = box.localToGlobal(Offset.zero) & box.size;
    _startOffset = _selectedIndex * DirectSelectWheel.itemExtentFor(_fieldRect);
    setState(
      () => _wheel = FixedExtentScrollController(initialItem: _selectedIndex),
    );
    _picker.show();
  }

  /// Finger moves down -> options further down the list come into the band.
  void _slide(LongPressMoveUpdateDetails details) {
    final wheel = _wheel;
    if (wheel == null || !wheel.hasClients) return;
    final max = wheel.position.maxScrollExtent;
    wheel.jumpTo(
      (_startOffset + details.localOffsetFromOrigin.dy).clamp(0, max),
    );
  }

  void _close({required bool pick}) {
    final wheel = _wheel;
    if (wheel == null) return;
    final index = wheel.hasClients ? wheel.selectedItem : wheel.initialItem;
    _picker.hide();
    setState(() => _wheel = null);
    WidgetsBinding.instance.addPostFrameCallback((_) => wheel.dispose());
    if (pick) {
      widget.onChanged?.call(
        widget.options[index.clamp(0, widget.options.length - 1)],
      );
    }
  }

  void _explain() {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Press and hold to choose')));
  }

  @override
  void dispose() {
    _wheel?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
    final wheel = _wheel;
    return FieldLabel(
      text: widget.label,
      required: widget.required,
      child: OverlayPortal(
        overlayLocation: OverlayChildLocation.rootOverlay,
        controller: _picker,
        overlayChildBuilder: (context) => wheel == null
            ? const SizedBox.shrink()
            : DirectSelectOverlay(
                fieldRect: _fieldRect,
                options: widget.options,
                wheel: wheel,
              ),
        child: GestureDetector(
          onTap: enabled ? _explain : null,
          onLongPressStart: enabled ? (_) => _open() : null,
          onLongPressMoveUpdate: enabled ? _slide : null,
          onLongPressEnd: enabled ? (_) => _close(pick: true) : null,
          onLongPressCancel: enabled ? () => _close(pick: false) : null,
          child: DropdownBox(
            key: _boxKey,
            text: _selected,
            hint: _hint,
            isOpen: wheel != null,
            enabled: enabled,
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
  final bool enabled;

  const DropdownBox({
    super.key,
    required this.text,
    required this.hint,
    required this.isOpen,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      isFocused: isOpen,
      isEmpty: text == null,
      decoration: appInputDecoration(
        hint: hint,
        suffixIcon: const Icon(
          Icons.unfold_more_rounded,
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
    );
  }
}

/// DirectSelect-style picker: the page is blurred and the options form a
/// full-height wheel whose highlighted band sits exactly on the field. The
/// field's own long-press gesture drives [wheel] and closes it.
class DirectSelectOverlay extends StatelessWidget {
  final Rect fieldRect;
  final List<String> options;
  final FixedExtentScrollController wheel;

  const DirectSelectOverlay({
    super.key,
    required this.fieldRect,
    required this.options,
    required this.wheel,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: const ColoredBox(color: Color(0xCCFFFFFF)),
            ),
          ),
          DirectSelectWheel(
            fieldRect: fieldRect,
            options: options,
            controller: wheel,
          ),
        ],
      ),
    );
  }
}

/// The option wheel of a [DirectSelectOverlay], centred on the field.
class DirectSelectWheel extends StatefulWidget {
  final Rect fieldRect;
  final List<String> options;
  final FixedExtentScrollController controller;

  const DirectSelectWheel({
    super.key,
    required this.fieldRect,
    required this.options,
    required this.controller,
  });

  static double itemExtentFor(Rect fieldRect) =>
      fieldRect.height < 48 ? 48 : fieldRect.height;

  @override
  State<DirectSelectWheel> createState() => _DirectSelectWheelState();
}

class _DirectSelectWheelState extends State<DirectSelectWheel> {
  late int _current = widget.controller.initialItem;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context);
    final itemExtent = DirectSelectWheel.itemExtentFor(widget.fieldRect);
    final center = widget.fieldRect.center.dy;
    final above = center - screen.viewPadding.top - 8;
    final below = screen.size.height - screen.viewPadding.bottom - 8 - center;
    final room = above < below ? above : below;
    final half = room < itemExtent ? itemExtent : room;
    return Stack(
      children: [
        Positioned(
          left: widget.fieldRect.left,
          width: widget.fieldRect.width,
          top: center - itemExtent / 2,
          height: itemExtent,
          child: const DirectSelectBand(),
        ),
        Positioned(
          left: widget.fieldRect.left,
          width: widget.fieldRect.width,
          top: center - half,
          height: half * 2,
          child: ListWheelScrollView.useDelegate(
            controller: widget.controller,
            itemExtent: itemExtent,
            diameterRatio: 3,
            perspective: 0.002,
            overAndUnderCenterOpacity: 0.45,
            physics: const NeverScrollableScrollPhysics(), // driven by the finger on the field
            onSelectedItemChanged: (index) => setState(() => _current = index),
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
