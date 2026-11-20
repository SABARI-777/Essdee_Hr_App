import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/formatters.dart';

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
    fillColor: const Color(0xFFF8F9FB),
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
    final parts = value?.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: parts == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
    );
    if (picked != null) {
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      onChanged?.call('$hh:$mm');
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

/// Dropdown with a "Select ..." hint.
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
    final enabled = onChanged != null;
    return FieldLabel(
      text: label,
      required: required,
      child: DropdownButtonFormField<String>(
        // key: rebuild when the value changes from outside (e.g. data loaded)
        key: ValueKey('$label:$value'),
        initialValue: options.contains(value) ? value : null,
        isExpanded: true,
        decoration: appInputDecoration(),
        hint: Text('Select $label', style: const TextStyle(fontSize: 14)),
        style: TextStyle(
          fontSize: 14,
          color: enabled ? AppColors.ink : AppColors.muted,
        ),
        items: [
          for (final option in options)
            DropdownMenuItem(value: option, child: Text(option)),
        ],
        onChanged: enabled ? (v) => v == null ? null : onChanged!(v) : null,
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
                            color: AppColors.ink,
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
