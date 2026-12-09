import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';

/// Hour / minute / AM-PM wheels in a dialog centred on the screen.
/// Returns `"HH:mm"` in 24-hour format; opens at [initialTime], else 09:00.
Future<String?> showWheelTimePicker({required BuildContext context, String? initialTime}) =>
    showDialog<String>(context: context, builder: (_) => _TimePickerDialog(initialTime));

class _TimePickerDialog extends StatefulWidget {
  final String? initialTime;

  const _TimePickerDialog(this.initialTime);

  @override
  State<_TimePickerDialog> createState() => _TimePickerDialogState();
}

class _TimePickerDialogState extends State<_TimePickerDialog> {
  static const _itemExtent = 40.0;
  static const _periods = ['AM', 'PM'];

  // Wheel indexes: hour 0..11 means 1..12, minute 0..59, period 0 = AM.
  int _hour = 8;
  int _minute = 0;
  int _period = 0;
  late final FixedExtentScrollController _hourController;
  late final FixedExtentScrollController _minuteController;
  late final FixedExtentScrollController _periodController;

  @override
  void initState() {
    super.initState();
    final parts = widget.initialTime?.split(':');
    if (parts != null && parts.length >= 2) {
      final h24 = (int.tryParse(parts[0]) ?? 9).clamp(0, 23);
      _minute = (int.tryParse(parts[1]) ?? 0).clamp(0, 59);
      _period = h24 >= 12 ? 1 : 0;
      _hour = (h24 % 12 == 0 ? 12 : h24 % 12) - 1;
    }
    _hourController = FixedExtentScrollController(initialItem: _hour);
    _minuteController = FixedExtentScrollController(initialItem: _minute);
    _periodController = FixedExtentScrollController(initialItem: _period);
  }

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    _periodController.dispose();
    super.dispose();
  }

  String get _selectedTime {
    final h24 = (_hour + 1) % 12 + (_period == 1 ? 12 : 0);
    return '${h24.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}';
  }

  /// A [loop] wheel goes round like a clock: after 59 comes 00, before 00 comes 59.
  Widget _wheel(FixedExtentScrollController controller, int count, int selected, ValueChanged<int> onChanged,
          String Function(int index) label, {bool loop = false}) =>
      Expanded(
        child: _WheelColumn(
          controller: controller,
          itemCount: count,
          itemExtent: _itemExtent,
          selected: selected,
          loop: loop,
          // A looping wheel counts on past either end; iOS bounce can too on a plain one.
          onSelectedItemChanged: (index) => setState(() => onChanged(loop ? index % count : index.clamp(0, count - 1))),
          labelBuilder: label,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                const Expanded(
                  child: Text(
                    'Select Time',
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(onPressed: () => Navigator.pop(context, _selectedTime), child: const Text('Done')),
              ],
            ),
          ),
          const Divider(height: 1),
          SizedBox(
            height: 210,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: _itemExtent,
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(8)),
                ),
                Row(
                  children: [
                    _wheel(_hourController, 12, _hour, (i) => _hour = i, (i) => '${i + 1}', loop: true),
                    _wheel(_minuteController, 60, _minute, (i) => _minute = i, (i) => i.toString().padLeft(2, '0'),
                        loop: true),
                    _wheel(_periodController, _periods.length, _period, (i) => _period = i, (i) => _periods[i]),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _WheelColumn extends StatelessWidget {
  final FixedExtentScrollController controller;
  final int itemCount;
  final double itemExtent;
  final int selected;
  final bool loop;
  final ValueChanged<int> onSelectedItemChanged;
  final String Function(int index) labelBuilder;

  const _WheelColumn({
    required this.controller,
    required this.itemCount,
    required this.itemExtent,
    required this.selected,
    required this.loop,
    required this.onSelectedItemChanged,
    required this.labelBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return ListWheelScrollView.useDelegate(
      controller: controller,
      itemExtent: itemExtent,
      perspective: 0.003,
      diameterRatio: 1.4,
      physics: const FixedExtentScrollPhysics(),
      onSelectedItemChanged: onSelectedItemChanged,
      childDelegate: loop
          ? ListWheelChildLoopingListDelegate(children: [for (var i = 0; i < itemCount; i++) _item(context, i)])
          : ListWheelChildBuilderDelegate(childCount: itemCount, builder: _item),
    );
  }

  Widget _item(BuildContext context, int index) {
    final isSelected = index == selected;
    return Center(
      child: Text(
        labelBuilder(index),
        // Large text must shrink to the wheel row, not spill out of it.
        maxLines: 1,
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
        style: TextStyle(
          fontSize: isSelected ? 20 : 16,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          color: isSelected ? AppColors.accent : AppColors.muted,
        ),
      ),
    );
  }
}
