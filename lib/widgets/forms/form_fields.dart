import 'package:material_ui/material_ui.dart';

import 'wheel_time_picker.dart';
import '../../constants/app_colors.dart';
import '../../utils/formatters.dart';

/// Form building blocks styled like the HTML (label.f, grey filled inputs).

InputDecoration appInputDecoration({String? hint, Widget? suffixIcon}) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: color),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: AppColors.muted, fontSize: 14),
    isDense: true,
    filled: true,
    fillColor: AppColors.field,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    suffixIcon: suffixIcon,
    enabledBorder: border(AppColors.line),
    disabledBorder: border(AppColors.line),
    focusedBorder: border(AppColors.accent),
  );
}

/// Label above a field. Red * when required.
class FieldLabel extends StatelessWidget {
  final String text;
  final bool required;
  final Widget child;

  const FieldLabel({
    super.key,
    required this.text,
    required this.child,
    this.required = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: text,
              children: [
                if (required)
                  const TextSpan(
                    text: ' *',
                    style: TextStyle(color: AppColors.bad),
                  ),
              ],
            ),
            style: const TextStyle(fontSize: 13, color: AppColors.ink),
          ),
          const SizedBox(height: 5),
          child,
        ],
      ),
    );
  }
}

/// Grey read-only box (Employee, Company, Total Leave Days...).
class ReadOnlyField extends StatelessWidget {
  final String label;
  final String value;

  const ReadOnlyField({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return FieldLabel(
      text: label,
      child: InputDecorator(
        decoration: appInputDecoration(),
        child: Text(
          value,
          style: const TextStyle(fontSize: 14, color: AppColors.muted),
        ),
      ),
    );
  }
}

/// Tappable box that opens the date picker.
class DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime>? onChanged; // null -> disabled
  final bool required;

  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.required = true,
  });

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) onChanged?.call(picked);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return FieldLabel(
      text: label,
      required: required,
      child: _PickerBox(
        text: value == null ? 'dd/mm/yyyy' : formatNumericDate(value!),
        isPlaceholder: value == null,
        enabled: enabled,
        icon: Icons.calendar_today_outlined,
        onTap: enabled ? () => _pick(context) : null,
      ),
    );
  }
}

/// Tappable box that opens the time picker. Value is "HH:mm".
/// Tappable box that opens the time picker. Value is "HH:mm".
class TimeField extends StatelessWidget {
  final String label;
  final String? value;
  final ValueChanged<String>? onChanged;

  const TimeField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  Future<void> _pick(BuildContext context) async {
    final picked = await showWheelTimePicker(
      context: context,
      initialTime: value,
    );
    if (picked != null) {
      onChanged?.call(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return FieldLabel(
      text: label,
      required: true,
      child: _PickerBox(
        text: value == null ? '--:--' : formatTime(value),
        isPlaceholder: value == null,
        enabled: enabled,
        icon: Icons.schedule_outlined,
        onTap: enabled ? () => _pick(context) : null,
      ),
    );
  }
}

class _PickerBox extends StatelessWidget {
  final String text;
  final bool isPlaceholder;
  final bool enabled;
  final IconData icon;
  final VoidCallback? onTap;

  const _PickerBox({
    required this.text,
    required this.isPlaceholder,
    required this.enabled,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: appInputDecoration(
          suffixIcon: Icon(icon, size: 18, color: AppColors.muted),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            color: isPlaceholder || !enabled ? AppColors.muted : AppColors.ink,
          ),
        ),
      ),
    );
  }
}

/// Dropdown with a "Select ..." hint. The option list opens right below the
/// field, as wide as the field, one row per option with a line between rows.
class DropdownField extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final selected = options.contains(value) ? value : null;
    return FieldLabel(
      text: label,
      required: required,
      child: LayoutBuilder(
        builder: (context, constraints) => MenuAnchor(
          alignmentOffset: const Offset(0, 4),
          style: MenuStyle(
            backgroundColor: const WidgetStatePropertyAll(Colors.white),
            elevation: const WidgetStatePropertyAll(2),
            padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            minimumSize: WidgetStatePropertyAll(Size(constraints.maxWidth, 0)),
            maximumSize: WidgetStatePropertyAll(
              Size(constraints.maxWidth, 320),
            ),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
                side: const BorderSide(color: AppColors.midLine),
              ),
            ),
          ),
          menuChildren: [
            for (final (index, option) in options.indexed)
              DropdownOptionRow(
                text: option,
                isSelected: option == selected,
                hasDivider: index < options.length - 1,
                width: constraints.maxWidth,
                onPressed: () => onChanged?.call(option),
              ),
          ],
          builder: (context, controller, _) => _DropdownBox(
            text: selected,
            hint: 'Select ${label.toLowerCase()}',
            isOpen: controller.isOpen,
            onTap: onChanged == null
                ? null
                : () => controller.isOpen
                      ? controller.close()
                      : controller.open(),
          ),
        ),
      ),
    );
  }
}

/// The closed field: value (or grey hint) and a down arrow.
class _DropdownBox extends StatelessWidget {
  final String? text;
  final String hint;
  final bool isOpen;
  final VoidCallback? onTap;

  const _DropdownBox({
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
          suffixIcon: const Icon(
            Icons.keyboard_arrow_down_rounded,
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

/// One option in the open dropdown list.
class DropdownOptionRow extends StatelessWidget {
  final String text;
  final bool isSelected;
  final bool hasDivider;
  final double width;
  final VoidCallback onPressed;

  const DropdownOptionRow({
    super.key,
    required this.text,
    required this.isSelected,
    required this.hasDivider,
    required this.width,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: hasDivider
            ? const Border(bottom: BorderSide(color: AppColors.line))
            : null,
      ),
      child: MenuItemButton(
        onPressed: onPressed,
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size(width, 44)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 14),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                isSelected ||
                    states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.focused)
                ? const Color(0xFFE2DCDC)
                : null,
          ),
          overlayColor: const WidgetStatePropertyAll(Color(0xFFE2DCDC)),
        ),
        child: Text(
          text,
          style: const TextStyle(fontSize: 14, color: AppColors.ink),
        ),
      ),
    );
  }
}

/// Multi-line text box.
class TextAreaField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool enabled;
  final bool required;
  final String? hint;

  const TextAreaField({
    super.key,
    required this.label,
    required this.controller,
    this.enabled = true,
    this.required = true,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return FieldLabel(
      text: label,
      required: required,
      child: TextField(
        controller: controller,
        enabled: enabled,
        minLines: 3,
        maxLines: 6,
        style: TextStyle(
          fontSize: 14,
          color: enabled ? AppColors.ink : AppColors.muted,
        ),
        decoration: appInputDecoration(
          hint: hint ?? 'Enter ${label.toLowerCase()}',
        ),
      ),
    );
  }
}

/// White card with a title, used to group form fields (.card.fg).
class FormSectionCard extends StatelessWidget {
  final String? title;
  final Widget? titleTrailing;
  final List<Widget> children;

  const FormSectionCard({
    super.key,
    this.title,
    this.titleTrailing,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    // Material (not a coloured Container) so ripples of ListTiles /
    // checkboxes inside the card stay visible.
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.cardBorder),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title!,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accent,
                          ),
                        ),
                      ),
                      ?titleTrailing,
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Two fields side by side (.two in the HTML).
class TwoColumns extends StatelessWidget {
  final Widget left;
  final Widget right;

  const TwoColumns({super.key, required this.left, required this.right});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        const SizedBox(width: 10),
        Expanded(child: right),
      ],
    );
  }
}
